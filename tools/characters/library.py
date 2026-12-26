"""All clips of the game by name."""

import actions
import locomotion


def clips(gender="male"):
    result = {}
    result.update(locomotion.clips(gender))
    result.update(actions.clips(gender))
    return result
