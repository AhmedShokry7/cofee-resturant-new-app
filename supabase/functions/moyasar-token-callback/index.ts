// Moyasar returns the cardholder here after its 3D Secure verification.
// No card or token data is accepted or written by this public endpoint.
Deno.serve(() => new Response(
  "ارجع إلى تطبيق New Coffee لإكمال الدفع أو حفظ البطاقة. سيتحقق التطبيق من الحالة مع مويسر.\nReturn to New Coffee to complete payment or card saving. The app will verify the status with Moyasar.",
  { headers: { "Content-Type": "text/plain; charset=utf-8" } },
));
