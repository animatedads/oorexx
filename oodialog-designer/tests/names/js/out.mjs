export let lines = [];
export default function show(...what) { lines.push(what); console.log(what.join(' ')); }
