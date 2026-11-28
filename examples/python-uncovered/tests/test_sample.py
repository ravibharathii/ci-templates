from sample import minutes_label


def test_under_an_hour() -> None:
    # The hour branch is deliberately untested: the coverage gate must fail this project.
    assert minutes_label(45) == "45 min"
