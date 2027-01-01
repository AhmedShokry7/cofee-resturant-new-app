export const AUTHORIZED_PROJECT_REF = "rvmrcmxktkfjaknohopv";

export function isAuthorizedDatabaseUrl(projectRef, value) {
  if (projectRef !== AUTHORIZED_PROJECT_REF || typeof value !== "string") {
    return false;
  }
  try {
    const url = new URL(value);
    return ["postgres:", "postgresql:"].includes(url.protocol) &&
      url.hostname.toLowerCase() === `db.${AUTHORIZED_PROJECT_REF}.supabase.co` &&
      (!url.port || url.port === "5432") &&
      url.pathname === "/postgres" &&
      url.username.length > 0 &&
      url.password.length > 0 &&
      !url.search &&
      !url.hash;
  } catch {
    return false;
  }
}
