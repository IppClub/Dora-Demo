// Load signal-tic-core.js first. All binary inputs may be supplied from an offline bundle.
globalThis.createSignalTIC = async function createSignalTIC({wasmBinary, cart, factory = SignalTicModule}) {
    const module = await factory({wasmBinary});
    const bytes = cart instanceof Uint8Array ? cart : new Uint8Array(cart);
    if (!bytes.length) throw new Error("Empty TIC cartridge");
    const source = module._malloc(bytes.length);
    module.HEAPU8.set(bytes, source);
    module._signal_open(source, bytes.length);
    let disposed = false;
    return {
        draw(frame, buttonsMask = 0) {
            if (disposed) throw new Error("TIC device is closed");
            if (!Number.isSafeInteger(frame) || frame < 0 || frame > 479)
                throw new RangeError("Groove Rider frame must be in [0, 479]");
            const ptr = module._signal_draw(frame, buttonsMask | 0);
            if (!ptr) throw new Error(module.UTF8ToString(module._signal_error()) || "TIC cartridge stopped");
            return module.HEAPU8.subarray(ptr, ptr + 240 * 136 * 4);
        },
        dispose() {
            if (!disposed) {
                disposed = true;
                module._signal_close();
                module._free(source);
            }
        }
    };
};
