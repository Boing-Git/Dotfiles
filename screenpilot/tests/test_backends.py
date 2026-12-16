import json
import unittest
from types import SimpleNamespace

import httpx

from PIL import Image

from screenpilot import backends, config
from screenpilot.actions import Action
from screenpilot.agent import Obs
from screenpilot.capture import Shot
from screenpilot.geometry import Frame

SHOT = Shot(b"\x89PNG fake", Frame(0, 0, 1920, 1080, 1000, 800))


def obs(*results, **kw):
    """A look at SHOT, after a plan whose actions did these."""
    return Obs(SHOT, "{}", results=list(results), **kw)


class Block(SimpleNamespace):
    def to_dict(self):
        return {k: v for k, v in vars(self).items()}


def tool(id, name, **input):
    return Block(type="tool_use", id=id, name=name, input=input, toolset_name="computer")


def reply(*content, stop="tool_use"):
    return SimpleNamespace(content=list(content), stop_reason=stop, stop_details=None)


class FakeClaude:
    def __init__(self, *responses):
        self.responses = list(responses)
        self.calls = []
        self.beta = SimpleNamespace(messages=SimpleNamespace(create=self.create))

    async def create(self, **kw):
        self.calls.append(json.loads(json.dumps(kw, default=lambda o: o.to_dict())))
        return self.responses.pop(0)


def last_results(call):
    return [b for b in call["messages"][-1]["content"] if b["type"] == "tool_result"]


class ClaudeTest(unittest.IsolatedAsyncioTestCase):
    def backend(self, *responses):
        self.fake = FakeClaude(*responses)
        return backends.Claude(dict(config.DEFAULTS, dotfiles="/nonexistent"), client=self.fake)

    async def test_ask_sends_the_question_before_the_screenshot(self):
        b = self.backend(reply(Block(type="text", text="Press Save."), stop="end_turn"))
        self.assertEqual(await b.ask("what now?", SHOT, "{}"), "Press Save.")
        call = self.fake.calls[0]
        content = call["messages"][0]["content"]
        self.assertEqual([c["type"] for c in content], ["text", "image"])
        self.assertIn("what now?", content[0]["text"])
        self.assertEqual(call["fallbacks"], "default")
        self.assertIn("untrusted", call["system"])

    async def test_a_batch_is_one_plan_its_results_go_back_with_the_screen_after(self):
        b = self.backend(reply(Block(type="text", text="Opening it."), tool("t1", "left_click", coordinate=[10, 20]),
                               tool("t2", "type", text="hello")),
                         reply(Block(type="text", text="Typed hello."), stop="end_turn"))
        s = b.session("type hello")
        # what Claude said before its actions is the first one's reason (the confirm check reads it)
        self.assertEqual((await s.step(obs())).actions, [Action("click", 10, 20, reason="Opening it."), Action("type", text="hello")])
        self.assertEqual((await s.step(obs("click done", "type done", notes="Only x 1–2% changed."))).actions,
                         [Action("done", text="Typed hello.")])
        first, second = self.fake.calls
        self.assertEqual(first["tools"][0]["type"], "computer_toolset_20260801")
        self.assertFalse(first["tools"][0]["configs"]["zoom"]["enabled"])
        self.assertEqual(first["output_config"]["effort"], "low")                   # a fast step by default
        self.assertEqual(first["system"][0]["cache_control"], {"type": "ephemeral"})  # the same rules each step: cached
        r1, r2 = last_results(second)
        self.assertEqual([r1["tool_use_id"], r2["tool_use_id"]], ["t1", "t2"])
        self.assertTrue(all(r["toolset_name"] == "computer" for r in (r1, r2)))
        self.assertEqual([c["type"] for c in r2["content"]], ["text", "text", "image"])  # what it did, what changed, the screen
        self.assertEqual(second["messages"][1]["role"], "assistant")     # its turn, passed back whole

    async def test_screenshot_is_answered_with_the_screen_now(self):
        b = self.backend(reply(tool("t1", "screenshot")), reply(Block(type="text", text="Done."), stop="end_turn"))
        self.assertEqual((await b.session("look").step(obs())).actions, [Action("done", text="Done.")])
        (result,) = last_results(self.fake.calls[1])
        self.assertEqual([c["type"] for c in result["content"]], ["image"])

    async def test_a_failure_fails_the_rest_of_its_batch_and_the_next_turn_may_think(self):
        b = self.backend(reply(tool("t1", "left_click", coordinate=[1, 1]), tool("t2", "type", text="x")),
                         reply(Block(type="text", text="Couldn't."), stop="end_turn"))
        s = b.session("x")
        await s.step(obs())
        self.assertEqual((await s.step(obs("refused: that is the STOP button", think=True))).actions,
                         [Action("done", text="Couldn't.")])
        r1, r2 = last_results(self.fake.calls[1])
        self.assertTrue(r1["is_error"])
        self.assertIn("STOP", r1["content"][0]["text"])
        self.assertTrue(r2["is_error"])
        self.assertEqual(r2["content"][0]["text"], "Not executed: an earlier computer action in this turn failed.")
        self.assertEqual(self.fake.calls[1]["output_config"]["effort"], "medium")

    async def test_only_the_last_screens_stay(self):
        b = self.backend(*[reply(tool(f"t{n}", "left_click", coordinate=[1, 1])) for n in range(5)],
                         reply(Block(type="text", text="ok"), stop="end_turn"))
        s = b.session("x")
        for _ in range(6):
            await s.step(obs("click done"))
        self.assertEqual(json.dumps(self.fake.calls[-1]["messages"]).count('"type": "image"'), backends.KEEP_IMAGES)

    def test_no_credentials_says_where_the_key_goes(self):
        import os
        from unittest import mock
        with mock.patch.dict(os.environ, {"HOME": "/nonexistent", "XDG_CONFIG_HOME": "/nonexistent"}, clear=True):
            with self.assertRaisesRegex(RuntimeError, "screenpilot/env"):
                backends.Claude(dict(config.DEFAULTS, dotfiles="/nonexistent"))

    async def test_a_shell_command_comes_back_without_toolset_name(self):
        b = self.backend(reply(Block(type="tool_use", id="t1", name="media", input={"action": "play"}, toolset_name=None)),
                         reply(Block(type="text", text="Playing."), stop="end_turn"))
        s = b.session("play music")
        self.assertEqual((await s.step(obs())).actions, [Action("tool", target="media", text='{"action": "play"}')])
        await s.step(obs("media -> ok: playing"))
        (r,) = last_results(self.fake.calls[1])
        self.assertNotIn("toolset_name", r)
        self.assertEqual(r["content"][0]["text"], "media -> ok: playing")

    async def test_refusal_is_an_error(self):
        b = self.backend(reply(stop="refusal"))
        with self.assertRaisesRegex(RuntimeError, "declined"):
            await b.ask("?", SHOT, "{}")


def local(*answers):
    seen = []

    def handler(request):
        seen.append(json.loads(request.content))
        return httpx.Response(200, json={"choices": [{"message": {"content": answers[len(seen) - 1]}}]})
    cfg = dict(config.DEFAULTS, dotfiles="/nonexistent", localUrl="http://127.0.0.1:8080/v1")  # llama.cpp-style
    b = backends.Local(cfg, http=httpx.AsyncClient(transport=httpx.MockTransport(handler)))
    return b, seen


class OllamaTest(unittest.IsolatedAsyncioTestCase):
    async def test_ollama_gets_its_own_api_with_room_for_the_screenshot(self):
        seen = []

        def handler(request):
            seen.append((str(request.url), json.loads(request.content)))
            return httpx.Response(200, json={"message": {"content": "<think>x</think>It is VSCodium."}})
        b = backends.Local(dict(config.DEFAULTS, dotfiles="/nonexistent"),
                           http=httpx.AsyncClient(transport=httpx.MockTransport(handler)))
        self.assertEqual(await b.ask("what is open?", SHOT, "{}"), "It is VSCodium.")
        url, body = seen[0]
        self.assertEqual(url, "http://127.0.0.1:11434/api/chat")
        self.assertGreaterEqual(body["options"]["num_ctx"], 16384)
        self.assertFalse(body["think"])
        self.assertEqual(len(body["messages"][-1]["images"]), 1)

    async def test_a_plan_comes_at_once_unless_the_last_step_failed(self):
        seen = []

        def handler(request):
            seen.append(json.loads(request.content))
            return httpx.Response(200, json={"message": {"content": '{"reason": "r", "actions": [{"action": "wait"}], "expect": "e"}'}})
        b = backends.Local(dict(config.DEFAULTS, dotfiles="/nonexistent"),
                           http=httpx.AsyncClient(transport=httpx.MockTransport(handler)))
        plan = await b.session("play music").step(obs())
        self.assertEqual((plan.actions, plan.expect), ([Action("wait", reason="r")], "e"))
        body = seen[0]
        self.assertEqual(body["format"]["required"], ["reason", "actions", "expect"])  # it always says why and what it expects
        self.assertLessEqual(body["options"]["num_predict"], 1000)
        # the rules first, then the task and windows, then the screen: the same start each step, for Ollama to reuse
        self.assertEqual([m["role"] for m in body["messages"]], ["system", "user", "user", "assistant"])
        self.assertIn("Task: play music", body["messages"][1]["content"])
        self.assertEqual(len(body["messages"][2]["images"]), 1)
        self.assertEqual(body["messages"][3], {"role": "assistant", "content": "<think>\n\n</think>\n\n"})  # no thinking
        await b.session("x").step(obs(think=True))
        self.assertEqual(seen[1]["messages"][-1]["role"], "user")          # after a failed step it may think
        self.assertEqual(seen[1]["options"]["num_predict"], backends.MAX_TOKENS["think"])

    async def test_thinking_cut_short_is_closed_and_answered_from(self):
        seen = []
        replies = [{"content": "", "thinking": "<think>\nThe music is a command"}, {"content": '{"action": "wait"}'}]

        def handler(request):
            seen.append(json.loads(request.content))
            return httpx.Response(200, json={"message": replies[len(seen) - 1]})
        b = backends.Local(dict(config.DEFAULTS, dotfiles="/nonexistent"),
                           http=httpx.AsyncClient(transport=httpx.MockTransport(handler)))
        self.assertEqual((await b.session("play music").step(obs())).actions, [Action("wait")])
        self.assertEqual(seen[1]["messages"][-1],
                         {"role": "assistant", "content": "<think>\nThe music is a command\n</think>\n\n"})
        self.assertEqual(seen[1]["messages"][-2]["role"], "user")          # in place of the empty one, not after it


class LocalTest(unittest.IsolatedAsyncioTestCase):
    async def test_ask_sends_image_and_question(self):
        b, seen = local("<think>hm</think>Click the blue button.")
        self.assertEqual(await b.ask("what now?", SHOT, "{}"), "Click the blue button.")
        user = seen[0]["messages"][-1]["content"]
        self.assertEqual([c["type"] for c in user], ["text", "image_url"])
        self.assertTrue(user[1]["image_url"]["url"].startswith("data:image/png;base64,"))
        self.assertEqual(seen[0]["model"], "qwen3-vl:8b")

    async def test_step_maps_per_mille_and_remembers_what_happened(self):
        b, seen = local('{"reason": "menu", "actions": [{"action": "click", "x": 500, "y": 500}], "expect": "it opens"}',
                        '{"action": "done", "text": "ok"}')
        s = b.session("open the menu")
        self.assertEqual((await s.step(obs())).actions, [Action("click", 500, 400, reason="menu")])
        self.assertEqual((await s.step(obs("click done"))).actions, [Action("done", text="ok")])
        self.assertIn("1. click (500, 500) (menu), expecting: it opens -> click done", seen[1]["messages"][-1]["content"][0]["text"])

    async def test_after_a_zoom_the_look_is_that_area_and_its_points_map_back(self):
        native = Image.new("RGB", (1920, 1080), "white")
        shot = Shot(b"png", Frame(0, 0, 1920, 1080, 1000, 800), img=native.resize((1000, 800)), native=native)
        b, seen = local('{"reason": "r", "actions": [{"action": "click", "x": 500, "y": 500}], "expect": "e"}')
        plan = await b.session("x").step(Obs(shot, "{}", look=(960, 540, 480, 270)))
        content = seen[0]["messages"][-1]["content"]
        self.assertEqual(sum(c["type"] == "image_url" for c in content), 1)   # one image: each costs ~1034 tokens
        self.assertIn("this look is only x 50–75%, y 50–75% of the screen, enlarged", content[0]["text"])
        self.assertAlmostEqual(plan.actions[0].x, 625)   # the closer look's middle, on the screenshot
        self.assertAlmostEqual(plan.actions[0].y, 500)

    async def test_two_retries_then_an_error(self):
        b, seen = local("no idea", "still none", '{"action": "wait"}')
        self.assertEqual((await b.session("x").step(obs())).actions, [Action("wait")])
        b, seen = local("no idea", "still no idea", "none at all")
        with self.assertRaisesRegex(RuntimeError, "local model"):
            await b.session("x").step(obs())
        self.assertEqual(len(seen), 3)


if __name__ == "__main__":
    unittest.main()
