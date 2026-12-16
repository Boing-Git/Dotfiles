import unittest

from screenpilot.actions import MAX_BATCH, Action, from_claude, plan_from_json
from screenpilot.geometry import Frame


class FromClaudeTest(unittest.TestCase):
    def test_clicks(self):
        self.assertEqual(from_claude("left_click", {"coordinate": [10, 20]}), Action("click", 10, 20))
        self.assertEqual(from_claude("right_click", {"coordinate": [1, 2]}), Action("right_click", 1, 2))
        self.assertEqual(from_claude("middle_click", {"coordinate": [1, 2]}), Action("middle_click", 1, 2))
        self.assertEqual(from_claude("double_click", {"coordinate": [1, 2]}), Action("double_click", 1, 2))
        self.assertEqual(from_claude("left_click", {"coordinate": [1, 2], "text": "ctrl+shift"}).keys, "ctrl+shift")

    def test_drag_move_scroll(self):
        self.assertEqual(from_claude("left_click_drag", {"start_coordinate": [1, 2], "coordinate": [3, 4]}),
                         Action("drag", 1, 2, 3, 4))
        self.assertEqual(from_claude("mouse_move", {"coordinate": [5, 6]}), Action("move", 5, 6))
        self.assertEqual(from_claude("scroll", {"scroll_direction": "down", "scroll_amount": 3, "coordinate": [5, 6]}),
                         Action("scroll", 5, 6, dy=3))
        self.assertEqual(from_claude("scroll", {"scroll_direction": "left", "scroll_amount": 2}), Action("scroll", dx=-2))

    def test_keyboard_and_the_rest(self):
        self.assertEqual(from_claude("type", {"text": "hi"}), Action("type", text="hi"))
        self.assertEqual(from_claude("key", {"text": "ctrl+l", "repeat": 2}), Action("key", keys="ctrl+l ctrl+l"))
        self.assertEqual(from_claude("wait", {"duration": 2}), Action("wait"))
        self.assertEqual(from_claude("screenshot", {}), Action("screenshot"))

    def test_members_screenpilot_switched_off_raise(self):
        for name in ("triple_click", "zoom", "hold_key", "left_mouse_down", "cursor_position", "bogus"):
            with self.assertRaises(ValueError, msg=name):
                from_claude(name, {})


class PlanFromJsonTest(unittest.TestCase):
    SIZE = (1000, 800)

    def one(self, text, commands=()):
        return plan_from_json(text, self.SIZE, commands).actions[0]

    def test_fenced_json_in_per_mille(self):
        self.assertEqual(self.one('```json\n{"action": "click", "x": 500, "y": 250}\n```'), Action("click", 500, 200))

    def test_prose_and_thinking_around_it(self):
        a = self.one('<think>hmm {"no": 1}</think> Sure! {"action": "type", "text": "a {b}", "reason": "fill"} done')
        self.assertEqual(a, Action("type", text="a {b}", reason="fill"))

    def test_every_kind(self):
        self.assertEqual(self.one('{"action": "drag", "x": 0, "y": 0, "x2": 1000, "y2": 1000}'), Action("drag", 0, 0, 1000, 800))
        self.assertEqual(self.one('{"action": "zoom", "x": 0, "y": 0, "x2": 500, "y2": 500}'), Action("zoom", 0, 0, 500, 400))
        self.assertEqual(self.one('{"action": "scroll", "x": 100, "y": 100, "direction": "up", "amount": 4}'),
                         Action("scroll", 100, 80, dy=-4))
        self.assertEqual(self.one('{"action": "key", "keys": "ctrl+a Delete"}'), Action("key", keys="ctrl+a Delete"))
        self.assertEqual(self.one('{"action": "focus", "window": "firefox"}'), Action("focus", target="firefox"))
        self.assertEqual(self.one('{"action": "done", "text": "Opened it."}'), Action("done", text="Opened it."))

    def test_bad_replies_raise(self):
        for bad in ("no json here", '{"action": "fly"}', '{"x": 1}', "[1, 2]", '{"action": "click", "x": "left"}',
                    '{"actions": []}', '{"actions": [1]}'):
            with self.assertRaises(ValueError, msg=bad):
                plan_from_json(bad, self.SIZE)

    def test_a_batch_in_order_with_its_why_on_the_first(self):
        p = plan_from_json('{"reason": "log in", "actions": [{"action": "click", "x": 100, "y": 100}, '
                           '{"action": "type", "text": "me"}, {"action": "key", "keys": "Return"}], "expect": "the inbox"}',
                           self.SIZE)
        self.assertEqual(p.actions, [Action("click", 100, 80, reason="log in"), Action("type", text="me"),
                                     Action("key", keys="Return")])
        self.assertEqual(p.expect, "the inbox")
        many = '{"actions": [' + ", ".join(['{"action": "wait"}'] * 9) + "]}"
        self.assertEqual(len(plan_from_json(many, self.SIZE).actions), MAX_BATCH)

    def test_a_point_on_a_closer_look_is_that_spot_on_the_screenshot(self):
        main = Frame(0, 0, 1920, 1080, 1000, 800)
        closer = Frame(960, 540, 480, 270, 960, 540)  # x 960–1440, y 540–810 of the layout, enlarged 2x
        p = plan_from_json('{"actions": [{"action": "click", "x": 500, "y": 500}]}', self.SIZE, closer=(main, closer))
        # its middle: layout (1200, 675), which is (625, 500) on the screenshot
        self.assertAlmostEqual(p.actions[0].x, 625)
        self.assertAlmostEqual(p.actions[0].y, 500)


if __name__ == "__main__":
    unittest.main()
