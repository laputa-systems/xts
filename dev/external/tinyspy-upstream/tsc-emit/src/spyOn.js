import { createInternalSpy, populateSpy, spies, } from './internal';
import { assert, define, defineValue, isType } from './utils';
import { S } from './constants';
let getDescriptor = (obj, method) => Object.getOwnPropertyDescriptor(obj, method);
let prototype = (fn, val) => {
    if (val != null && typeof val === 'function' && val.prototype != null) {
        // inherit prototype, keep original prototype chain
        Object.setPrototypeOf(fn.prototype, val.prototype);
    }
};
export function internalSpyOn(obj, methodName, mock) {
    assert(!isType('undefined', obj), 'spyOn could not find an object to spy upon');
    assert(isType('object', obj) || isType('function', obj), 'cannot spyOn on a primitive value');
    let [accessName, accessType] = (() => {
        if (!isType('object', methodName)) {
            return [methodName, 'value'];
        }
        if ('getter' in methodName && 'setter' in methodName) {
            throw new Error('cannot spy on both getter and setter');
        }
        if ('getter' in methodName) {
            return [methodName.getter, 'get'];
        }
        if ('setter' in methodName) {
            return [methodName.setter, 'set'];
        }
        throw new Error('specify getter or setter to spy on');
    })();
    let objDescriptor = getDescriptor(obj, accessName);
    let proto = Object.getPrototypeOf(obj);
    let protoDescriptor = proto && getDescriptor(proto, accessName);
    let originalDescriptor = objDescriptor || protoDescriptor;
    assert(originalDescriptor || accessName in obj, `${String(accessName)} does not exist`);
    let ssr = false;
    // vite ssr support - actual function is stored inside a getter
    if (accessType === 'value' &&
        originalDescriptor &&
        !originalDescriptor.value &&
        originalDescriptor.get) {
        accessType = 'get';
        ssr = true;
        mock = originalDescriptor.get();
    }
    let origin;
    if (originalDescriptor) {
        origin = originalDescriptor[accessType];
    }
    else if (accessType !== 'value') {
        origin = () => obj[accessName];
    }
    else {
        origin = obj[accessName];
    }
    let reassign = (cb) => {
        let { value, ...desc } = originalDescriptor || {
            configurable: true,
            writable: true,
        };
        if (accessType !== 'value') {
            delete desc.writable; // getter/setter can't have writable attribute at all
        }
        ;
        desc[accessType] = cb;
        define(obj, accessName, desc);
    };
    let restore = () => originalDescriptor
        ? define(obj, accessName, originalDescriptor)
        : reassign(origin);
    if (!mock)
        mock = origin;
    // let fn: SpyInternal
    // if (origin && S in origin) {
    //   fn = origin as SpyInternal
    // } else {
    let fn = createInternalSpy(mock);
    if (accessType === 'value') {
        prototype(fn, origin);
    }
    const state = fn[S];
    defineValue(state, 'restore', restore);
    defineValue(state, 'getOriginal', () => (ssr ? origin() : origin));
    defineValue(state, 'willCall', (newCb) => {
        state.impl = newCb;
        return fn;
    });
    // }
    reassign(ssr
        ? () => {
            prototype(fn, mock);
            return fn;
        }
        : fn);
    spies.add(fn);
    return fn;
}
export function spyOn(obj, methodName, mock) {
    const spy = internalSpyOn(obj, methodName, mock);
    populateSpy(spy);
    ['restore', 'getOriginal', 'willCall'].forEach((method) => {
        defineValue(spy, method, spy[S][method]);
    });
    return spy;
}
