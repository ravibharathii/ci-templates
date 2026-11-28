"""A function with two branches, so coverage can be partial."""


def minutes_label(minutes: int) -> str:
    if minutes >= 60:
        return f"{minutes // 60} h {minutes % 60} min"
    return f"{minutes} min"
