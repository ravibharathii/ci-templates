from sample import minutes_label


def test_under_an_hour() -> None:
    assert minutes_label(45) == "45 min"


def test_an_hour_or_more() -> None:
    assert minutes_label(90) == "1 h 30 min"
