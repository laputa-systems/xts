interface Address { city: string }
interface User { address?: Address }
declare const user: User;
const city: string = user.address.city;
