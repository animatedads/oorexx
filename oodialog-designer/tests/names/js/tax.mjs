export const rate = 2, tax = 3;
export class Base { name2 = 'nm'; hello(greeting) { return greeting + this.name2 + this.items?.length + rate; } }
const unused = tax; export { unused as other };
