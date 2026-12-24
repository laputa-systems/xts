import { Level, levels, log, later, Point, scoped, Widget } from "./main.EXT";

const print = (label, value) => console.log(label + " " + JSON.stringify(value));
print("enum", [levels, Level]);
const point = new Point(4);
print("point", [point, point.sum(), point.origin]);
const widget = new Widget();
print("widget", [widget.render(2), widget.area]);
print("scoped", scoped());
await later();
print("log", log);
