const APP_RETURN_URL = "com.newcoffee.customer://moyasar-return";

export function buildMoyasarAppReturnUrl(requestUrl: string): string {
  const target = new URL(APP_RETURN_URL);
  const incoming = new URL(requestUrl).searchParams;
  for (const key of ["id", "status", "message"]) {
    const value = incoming.get(key);
    if (value) target.searchParams.set(key, value);
  }
  return target.href;
}

export function moyasarCallbackResponse(requestUrl: string): Response {
  const target = buildMoyasarAppReturnUrl(requestUrl);
  return new Response(
    "Returning to New Coffee. If the app does not open, return to the app manually.",
    {
      status: 302,
      headers: {
        "Cache-Control": "no-store",
        "Content-Type": "text/plain; charset=utf-8",
        "Location": target,
      },
    },
  );
}
