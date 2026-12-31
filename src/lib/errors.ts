/** A problem worth showing the person, in plain words. */
export class UserError extends Error {
  constructor(message: string, readonly status = 400) {
    super(message);
  }
}
