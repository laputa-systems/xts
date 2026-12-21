interface Address { city: string }
interface User { address: Address }
declare const user: User;
const wrong: number = user.address.city;
