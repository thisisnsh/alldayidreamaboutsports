type Fields = Record<string, unknown>;
const write = (level: string, message: string, fields: Fields = {}) =>
  console.log(JSON.stringify({ at: new Date().toISOString(), level, message, ...fields }));

export const log = {
  info: (message: string, fields?: Fields) => write("info", message, fields),
  warn: (message: string, fields?: Fields) => write("warn", message, fields),
};
