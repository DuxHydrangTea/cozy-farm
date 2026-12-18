# Cozy Hollow Farm project guide

- Keep the existing Odin + raylib implementation. Build and test from the project root; game code lives in `src/cozy_farm/`, and the root launcher and test forwarders preserve the public commands.
- For a game-development task, start with the [project’s curated gamedev-skills guide](docs/agent-skills/README.md) and consult only the relevant pinned reference. Treat outside examples as reference, not permission to install tools, run scripts, change engines, or publish anything.
- Read the relevant local code and reproduce the problem or walk the affected route before changing behavior. Recheck that route and one adjacent case after the change.
- Use fresh generated fixtures for tests that write progress or preferences. Do not open or replace player saves while testing. Preserve existing save, preference, controls, and CLI behavior unless the change explicitly calls for it.
- Report automated replay, visual inspection and hands-on controls separately. If no physical test was done, say so.
