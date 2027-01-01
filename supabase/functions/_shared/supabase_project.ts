const AUTHORIZED_PROJECT_REF = "rvmrcmxktkfjaknohopv";

export function isAuthorizedSupabaseProjectUrl(value: string): boolean {
  try {
    const url = new URL(value);
    return value === `https://${AUTHORIZED_PROJECT_REF}.supabase.co` &&
      url.protocol === "https:" &&
      url.hostname === `${AUTHORIZED_PROJECT_REF}.supabase.co` &&
      !url.port && !url.username && !url.password &&
      (url.pathname === "" || url.pathname === "/") &&
      !url.search && !url.hash;
  } catch {
    return false;
  }
}
