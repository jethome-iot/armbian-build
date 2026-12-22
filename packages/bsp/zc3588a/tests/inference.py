"""Run deterministic quantized inference with CPU and Teflon in separate interpreters."""
import glob
import os
import time
import numpy as np
from ai_edge_litert.interpreter import Interpreter, load_delegate, OpResolverType

model = os.environ.get("MODEL", "conv2d.tflite")
def evaluate(delegates):
    interp = Interpreter(model_path=model, experimental_delegates=delegates,
                         experimental_op_resolver_type=OpResolverType.BUILTIN_WITHOUT_DEFAULT_DELEGATES,
                         num_threads=1)
    interp.allocate_tensors()
    ops = [op["op_name"] for op in interp._get_ops_details()]
    print(model, ops, flush=True)
    assert ("DELEGATE" in ops) == bool(delegates)
    inputs = interp.get_input_details()
    rng = np.random.default_rng(3588)
    results = []
    for trial in range(3):
        for t in inputs:
            bounds = np.iinfo(t["dtype"])
            x = rng.integers(bounds.min, bounds.max, size=t["shape"], dtype=t["dtype"])
            interp.set_tensor(t["index"], x)
        start = time.perf_counter_ns()
        interp.invoke()
        print("invoke_us", (time.perf_counter_ns() - start)//1000, flush=True)
        for t in interp.get_output_details():
            results.append(interp.get_tensor(t["index"]).astype(np.int32))
    return np.stack(results)

ref = evaluate([])
assert np.ptp(ref) > 0 and not np.array_equal(ref[0], ref[1])
plugin, = glob.glob("/usr/lib/teflon/libteflon.so", recursive=True)
out = evaluate([load_delegate(plugin)])
delta = np.abs(out - ref)
print("outputs", out.size, "max_abs_error", delta.max(), "mean", delta.mean(), flush=True)
assert delta.max() <= 1
print("NPU PASS")
