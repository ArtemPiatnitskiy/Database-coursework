from fastapi import HTTPException


def validate_history_period(start, end):
    if start is not None and end is not None and start >= end:
        raise HTTPException(422, "Начало периода должно быть раньше конца")
