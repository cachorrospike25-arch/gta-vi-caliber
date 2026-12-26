"""Where on the body is a vertex? Shared by skin parts and garments."""

import functools

import numpy as np

import bodies
import mhdata
import skeleton


class Regions:
    """Per-vertex measures over the full base mesh of one gender.

    arm: 0 at the shoulder joint, 1 elbow, 2 wrist, 3 knuckles (-1 off arm).
    leg: 0 at the hip joint, 1 knee, 2 ankle (-1 when not on a leg).
    neck: metres above the tilted plane through the base of the neck.
    """

    def __init__(self, gender: str) -> None:
        self.body = bodies.body(gender)
        points, pivots = self.body.points, self.body.pivots
        weights = self.body.weights
        index = skeleton.INDEX
        self.arm = np.full(len(points), -1.0)
        self.leg = np.full(len(points), -1.0)
        self.arm_share = np.zeros(len(points))
        self.leg_share = np.zeros(len(points))
        for side in skeleton.SIDES:
            sign = 1.0 if side == ".R" else -1.0
            names = ["upperarm", "shoulder", "forearm", "twist", "hand"]
            names += [f + str(i) for f in skeleton.FINGERS for i in (1, 2)]
            share = sum(weights[:, index[n + side]] for n in names)
            self.arm_share += share
            chain = [pivots[n + side] for n in ("upperarm", "forearm", "hand", "middle1")]
            along = chain_position(points, chain)
            mine = (share > 0.25) & (points[:, 0] * sign > 0)
            self.arm[mine] = along[mine]
            share = sum(weights[:, index[n + side]] for n in ("thigh", "shin", "foot", "toe"))
            self.leg_share += share
            chain = [pivots[n + side] for n in ("thigh", "shin", "foot")]
            along = chain_position(points, chain)
            mine = (share > 0.35) & (points[:, 0] * sign > -0.004)
            self.leg[mine] = along[mine]
        self.neck = self.body.neck_height
        self.height = points[:, 1]


def chain_position(points: np.ndarray, chain: list) -> np.ndarray:
    """Arc position along a joint chain, one unit per segment."""
    best = np.full(len(points), np.inf)
    result = np.zeros(len(points))
    last = len(chain) - 2
    for i in range(len(chain) - 1):
        a, b = chain[i], chain[i + 1]
        t = (points - a) @ (b - a) / np.dot(b - a, b - a)
        low = -10.0 if i == 0 else 0.0
        high = 10.0 if i == last else 1.0
        t = np.clip(t, low, high)
        gap = np.linalg.norm(points - (a + np.clip(t, 0, 1)[:, None] * (b - a)), axis=1)
        closer = gap < best
        best[closer] = gap[closer]
        result[closer] = t[closer] + i
    return result


@functools.lru_cache(maxsize=2)
def regions(gender: str) -> Regions:
    return Regions(gender)


def smoothstep(low, high, value):
    t = np.clip((value - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


__all__ = ["Regions", "regions", "smoothstep", "chain_position", "mhdata"]
