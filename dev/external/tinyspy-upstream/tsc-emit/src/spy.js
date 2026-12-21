import { createInternalSpy, populateSpy } from './internal';
export function spy(cb) {
    const spy = createInternalSpy(cb);
    populateSpy(spy);
    return spy;
}
