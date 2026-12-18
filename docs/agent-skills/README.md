# Game-development references for Cozy Hollow Farm

This is a documentation-only integration of [awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills), maintained by Abhishek Barali and contributors. It is pinned to the [reviewed commit](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/47ad654288b1dfa9056d8109af64e0e337e9e4d9). The upstream project is Apache-2.0; its [LICENSE](LICENSE) and [NOTICE](NOTICE) are reproduced unchanged. The checklist here is written for Cozy Farm. Upstream examples and scripts are not bundled, installed, or executed; this does not change Cozy Farm’s own license.

## Pick the relevant reference

| Task | Reference at the pinned commit | Apply it in Cozy Farm |
| --- | --- | --- |
| Choose an approach | [Router](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/47ad654288b1dfa9056d8109af64e0e337e9e4d9/router/SKILL.md) | Keep the Odin/raylib toolchain. Use the project’s existing APIs when a reference example uses a different engine. |
| Improve the whole experience | [Game Loop](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/47ad654288b1dfa9056d8109af64e0e337e9e4d9/skills/workflows/game-loop/SKILL.md) | Replay one representative route before and after a change. Finish by checking the exact candidate and keep time for evidence. |
| Change a panel or prompt | [Game UI/UX](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/47ad654288b1dfa9056d8109af64e0e337e9e4d9/skills/disciplines/game-ui-ux/SKILL.md) | Check readable English and Vietnamese at 960×600. Verify focus, confirm, cancel, and the return path with each supported input. |
| Change input or modal behavior | [Input Systems](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/47ad654288b1dfa9056d8109af64e0e337e9e4d9/skills/disciplines/input-systems/SKILL.md) | Separate single-press actions from held movement. Replay rapid device changes or focus loss and verify exactly one action on a fresh press. |
| Change progress, recovery or options | [Save Systems](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/47ad654288b1dfa9056d8109af64e0e337e9e4d9/skills/disciplines/save-systems/SKILL.md) | Use generated fixtures. Quit and reopen a named test profile in a fresh process, compare state, and separately check that damaged or newer files are protected. |
| Change a route or the economy | [Level Design](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/47ad654288b1dfa9056d8109af64e0e337e9e4d9/skills/disciplines/level-design/SKILL.md) and [Survival Crafting](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/47ad654288b1dfa9056d8109af64e0e337e9e4d9/skills/genres/survival-crafting/SKILL.md) | Walk the Farm–Town–Farm route without teleporting. Take a wrong turn or run short of seed, then check that getting back on track is clear and feasible. |

## Check and report

Use the existing root commands and fixtures described in the [project README](../../README.md) and [developer notes](../../DEVELOPMENT.md). Start with Odin tests and focused QA. When a native replay is appropriate, protect the player’s real saves and settings, and report scripted input, frame inspection, and actual hands-on testing separately. A capture or virtual controller never substitutes for physical input. This developer guide is not part of the portable Windows ZIP.
