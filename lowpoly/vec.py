"""Small vector helpers for the hot loops.

cross: numpy's cross product of two single 3-vectors, about ten times faster. np.cross is written for arrays of
vectors along any axis, and for one pair that general handling costs more than the product itself; a run of check.py
makes close to a million such calls. The same products and differences in the same order, so the answer is the
same to the last bit. Anything other than two float 3-vectors goes to np.cross unchanged."""
import numpy as np


def cross(a, b):
    if type(a) is np.ndarray and type(b) is np.ndarray and a.shape == (3,) == b.shape \
            and a.dtype == np.float64 and b.dtype == np.float64:
        a0, a1, a2 = a.tolist(); b0, b1, b2 = b.tolist()
        return np.array((a1 * b2 - a2 * b1, a2 * b0 - a0 * b2, a0 * b1 - a1 * b0))
    return np.cross(a, b)
