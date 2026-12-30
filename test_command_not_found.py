"""Tests for the command-not-found alias prompt in zsh/common.zsh."""

import os
import pty
import select
import shutil
import tempfile
import time
import unittest
from pathlib import Path

COMMON = Path(__file__).resolve().parent / "zsh" / "common.zsh"
PROMPT = "READY$ "


@unittest.skipUnless(shutil.which("zsh"), "zsh is not installed")
class CommandNotFoundTest(unittest.TestCase):
    """Drive an interactive zsh over a pty with a throwaway home directory."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.aliases = self.home / ".zsh_typo_aliases"
        (self.home / ".zshrc").write_text(
            "DOTFILES_OPTS=(common)\n"
            f"source {COMMON}\n"
            f"PROMPT='{PROMPT}'\n"
            "unsetopt zle prompt_cr prompt_sp\n"
            "greet() { print -r -- \"hello:$*\" }\n"
            "wrapper() { missing_inner }\n",
            encoding="utf-8",
        )
        self.start()

    def start(self):
        """Open a new shell and wait for its prompt."""
        pid, fd = pty.fork()
        if pid == 0:
            env = {
                "HOME": str(self.home),
                "PATH": os.environ["PATH"],
                "TERM": "xterm",
            }
            os.execvpe("zsh", ["zsh", "-d", "-i"], env)
        self.fd = fd
        self.addCleanup(self.stop, pid, fd)
        self.read_until(PROMPT)

    @staticmethod
    def stop(pid, fd):
        """Hang up the shell and reap it."""
        os.close(fd)
        os.waitpid(pid, 0)

    def read_until(self, text, timeout=15):
        """Return output up to and including text."""
        output = ""
        deadline = time.monotonic() + timeout
        while text not in output:
            ready, _, _ = select.select([self.fd], [], [], 0.2)
            if ready:
                output += os.read(self.fd, 4096).decode(errors="replace")
            elif time.monotonic() > deadline:
                self.fail(f"timed out waiting for {text!r}; got {output!r}")
        return output

    def send(self, line, until=PROMPT):
        """Type a line and return the output that follows."""
        os.write(self.fd, (line + "\n").encode())
        return self.read_until(until)

    def test_alias_works_now_and_in_a_new_shell(self):
        """The alias applies in this shell and persists to the next one."""
        output = self.send(
            "graet laundry",
            until="What did you mean by 'graet'? (default: do nothing)\r\n> ",
        )
        self.assertIn("zsh: command not found: graet", output)
        output = self.send("greet")
        self.assertIn(
            "\x1b[32mgraet\x1b[0m is now aliased to \x1b[32mgreet\x1b[0m.", output
        )
        self.assertIn("hello:laundry", self.send("graet laundry"))
        self.start()
        self.assertIn("hello:laundry", self.send("graet laundry"))

    def test_target_with_arguments_and_quotes(self):
        """Quotes and variables in the answer survive being saved."""
        self.send("graet", until="> ")
        self.send("greet \"it's\" $HOME")
        self.assertIn(f"hello:it's {self.home} x", self.send("graet x"))

    def test_empty_answer_skips(self):
        """Pressing Enter saves nothing."""
        self.send("graet", until="> ")
        self.send("")
        self.assertFalse(self.aliases.exists())

    def test_unknown_target_is_rejected(self):
        """An answer that is not a command saves nothing."""
        self.send("graet", until="> ")
        self.assertIn("grete is not a command either", self.send("grete"))
        self.assertFalse(self.aliases.exists())

    def test_no_prompt_unless_typed(self):
        """Functions, pipelines, and substitutions only print the error."""
        for line in ("wrapper", "graet | cat", "echo $(graet)", "echo hi | graet"):
            with self.subTest(line=line):
                output = self.send(line)
                self.assertIn("command not found", output)
                self.assertNotIn("What did you mean", output)

    def test_no_prompt_from_sourced_file(self):
        """Sourced files only print the error."""
        script = self.home / "script.zsh"
        script.write_text("missing_in_script\n", encoding="utf-8")
        output = self.send(f"source {script}")
        self.assertIn("command not found: missing_in_script", output)
        self.assertNotIn("What did you mean", output)

    def test_status_is_still_127(self):
        """The usual exit status is kept."""
        self.send("graet", until="> ")
        self.send("")
        self.assertIn("status=127", self.send("echo status=$?"))


if __name__ == "__main__":
    unittest.main()
