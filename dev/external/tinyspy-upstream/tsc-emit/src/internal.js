import { assert, define, defineValue, isPromise, isType } from './utils';
import { S } from './constants';
export let spies = new Set();
let reset = (state) => {
    state.called = false;
    state.callCount = 0;
    state.calls = [];
    state.results = [];
    state.resolves = [];
    state.next = [];
};
let defineState = (spy) => {
    define(spy, S, { value: { reset: () => reset(spy[S]) } });
    return spy[S];
};
export let getInternalState = (spy) => {
    return (spy[S] || defineState(spy));
};
export function createInternalSpy(cb) {
    assert(isType('function', cb) || isType('undefined', cb), 'cannot spy on a non-function value');
    let fn = function (...args) {
        const state = getInternalState(fn);
        state.called = true;
        state.callCount++;
        state.calls.push(args);
        const next = state.next.shift();
        if (next) {
            state.results.push(next);
            const [type, result] = next;
            if (type === 'ok') {
                return result;
            }
            throw result;
        }
        // it can be thrown (anything can be thrown),
        // it can be a return value
        // it can be undefined, if there is no mocking function
        let result;
        let type = 'ok';
        const resultIndex = state.results.length;
        if (state.impl) {
            try {
                if (new.target) {
                    result = Reflect.construct(state.impl, args, new.target);
                }
                else {
                    result = state.impl.apply(this, args);
                }
                type = 'ok';
            }
            catch (err) {
                result = err;
                type = 'error';
                state.results.push([type, err]);
                throw err;
            }
        }
        let resultTuple = [type, result];
        if (isPromise(result)) {
            result.then((r) => (state.resolves[resultIndex] = ['ok', r]), (e) => (state.resolves[resultIndex] = ['error', e]));
        }
        state.results.push(resultTuple);
        return result;
    };
    defineValue(fn, '_isMockFunction', true);
    defineValue(fn, 'length', cb ? cb.length : 0);
    defineValue(fn, 'name', cb ? cb.name || 'spy' : 'spy');
    const I = getInternalState(fn);
    I.reset();
    I.impl = cb;
    return fn;
}
export function populateSpy(spy) {
    const I = getInternalState(spy);
    // already populated
    if ('returns' in spy) {
        return;
    }
    define(spy, 'returns', {
        get: () => I.results.map(([, r]) => r),
    });
    [
        'called',
        'callCount',
        'results',
        'resolves',
        'calls',
        'reset',
        'impl',
    ].forEach((n) => define(spy, n, { get: () => I[n], set: (v) => (I[n] = v) }));
    defineValue(spy, 'nextError', (error) => {
        I.next.push(['error', error]);
        return I;
    });
    defineValue(spy, 'nextResult', (result) => {
        I.next.push(['ok', result]);
        return I;
    });
}
