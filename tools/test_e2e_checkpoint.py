import copy
import unittest

import playtest_report
import qa_end_to_end


def trace(studio=False):
    contract = qa_end_to_end.STUDIO_STAGES if studio else qa_end_to_end.TOWN_STAGES
    return "\n".join(f"PLAYTEST_STAGE id={name} mode=keyboard area={area} day={day} "
                     f"elapsed={i}.25 viewport=960x600" for i, (name, area, day) in enumerate(contract))


class EndToEndCheckpointTest(unittest.TestCase):
    def test_both_complete_traces(self):
        for studio in (False, True):
            text = trace(studio)
            qa_end_to_end.verify_native_stages(text, playtest_report.stages_from_log(text), studio=studio)

    def test_names_alone_cannot_substitute_for_actual_dawn(self):
        text = trace()
        rows = playtest_report.stages_from_log(text)
        for changes in (dict(area="Town"), dict(day=2), dict(mode="virtual-pad"),
                        dict(viewport=[1280, 720]), dict(elapsed_game_seconds=1.0),
                        dict(elapsed_game_seconds=float("nan"))):
            with self.subTest(changes=changes):
                candidate = copy.deepcopy(rows)
                candidate[-1].update(changes)
                with self.assertRaises(ValueError):
                    qa_end_to_end.verify_native_stages(text, candidate, studio=False)

    def test_malformed_duplicate_or_missing_trace_is_refused(self):
        good = trace()
        for bad in (good + "\nPLAYTEST_STAGE broken", good + "\n" + good.splitlines()[-1],
                    "\n".join(good.splitlines()[:-1])):
            with self.assertRaises(ValueError):
                qa_end_to_end.verify_native_stages(bad, playtest_report.stages_from_log(bad), studio=False)


if __name__ == "__main__":
    unittest.main()
