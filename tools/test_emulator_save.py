# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools"""

import contextlib
import io
import unittest
from unittest import mock

import emulator_save


class Phone(emulator_save.SaveCheck):
    """Back closes the keyboard if it is open, then Android's window, and then
    leaves the app. The window takes `closing` seconds to go, and the app says
    something `message` seconds later. `blind` are looks at a moving screen."""

    LOOK = 1.5

    def __init__(self, keyboard=False, closing=1.0, message=0.5, blind=()):
        self.now = 0.0
        self.keyboard, self.closing, self.message = keyboard, closing, message
        self.blind = set(blind)
        self.looks = self.backs = 0
        self.closed = None
        self.left = False

    def monotonic(self):
        return self.now

    def sleep(self, seconds):
        self.now += seconds

    def shell(self, command, **options):
        assert command == "input keyevent KEYCODE_BACK"
        self.backs += 1
        if self.closed is not None and self.now >= self.closed:
            self.left = True
        elif self.keyboard:
            self.keyboard = False
        else:
            self.closed = self.now + self.closing

    def nodes(self):
        self.now += self.LOOK
        self.looks += 1
        if self.looks in self.blind:
            return []
        if self.left:
            words = ["Email", "Gallery"]
        elif self.closed is None or self.now < self.closed:
            words = ["Downloads", "SAVE"]
        elif self.message is None or self.now < self.closed + self.message:
            words = ["Save as a file"]
        else:
            words = ["Not saved\nYou didn\u2019t choose a place", "Save as a file"]
        return [(it, (0, 0), True) for it in words]

    def picture(self, name):
        pass


class CloseWindowTest(unittest.TestCase):
    def close(self, **options):
        phone = Phone(**options)
        with (
            mock.patch.object(emulator_save, "time", phone),
            contextlib.redirect_stdout(io.StringIO()),
        ):
            try:
                phone.close_window()
            except SystemExit as failure:
                return phone, str(failure)
        return phone, None

    def test_one_back_and_the_app_says_so(self):
        phone, failure = self.close()
        self.assertEqual((phone.backs, failure), (1, None))

    def test_a_second_back_if_the_first_only_closed_the_keyboard(self):
        phone, failure = self.close(keyboard=True)
        self.assertEqual((phone.backs, failure), (2, None))

    def test_no_back_too_many_while_the_app_is_slow_or_the_screen_moves(self):
        for options in [
            {"message": 10},
            {"blind": range(1, 8)},
            {"closing": 2.5, "message": 6, "blind": [2, 3]},
        ]:
            with self.subTest(options):
                phone, failure = self.close(**options)
                self.assertEqual((phone.backs, phone.left, failure), (1, False, None))

    def test_an_app_that_says_nothing_still_fails(self):
        phone, failure = self.close(message=None)
        self.assertIn("nothing on the screen says 'Not saved'", failure)
        self.assertEqual(phone.backs, 1)


if __name__ == "__main__":
    unittest.main()
