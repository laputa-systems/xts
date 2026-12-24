import anonymous, * as forms from "./main.EXT";

const print = (label, value) => console.log(label + " " + JSON.stringify(value));
print("countdown", [...forms.countdown(3)]);
print("nested", [...forms.nested()]);
const talk = forms.conversation();
print("conversation", [talk.next().value, talk.next("Ann").value, talk.next("21")]);
const seen = [];
for await (const tick of forms.ticks(4)) seen.push(tick);
for await (const late of forms.series.later()) seen.push(late);
print("ticks", seen.concat([...forms.series]));
print("tagged", forms.tagged);
const savings = new forms.Savings(5).add(20);
print("account", [savings.describe(), forms.Account.label, forms.Account.opened(), forms.Account.owns(savings), forms.Account.owns({})]);
print("widen", [forms.widen("a"), forms.widen(1)]);
print("swap", forms.swap([{ id: 1, "full name": "Ann Lee", tags: ["x", "y"] }, { id: 2, "full name": "Bo", tags: [] }]));
print("sequences", forms.sequences());
print("modules", [forms.depth, forms.here, await forms.lazily, anonymous(), anonymous.name]);
