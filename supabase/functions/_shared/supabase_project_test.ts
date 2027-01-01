import { assertEquals } from "jsr:@std/assert@1.0.14";
import { isAuthorizedSupabaseProjectUrl } from "./supabase_project.ts";

Deno.test("only the verified New Coffee Supabase project is accepted", () => {
  assertEquals(
    isAuthorizedSupabaseProjectUrl(
      "https://rvmrcmxktkfjaknohopv.supabase.co",
    ),
    true,
  );
  for (const value of [
    "https://ldnjeyytwenxrteggjry.supabase.co",
    "http://rvmrcmxktkfjaknohopv.supabase.co",
    "https://rvmrcmxktkfjaknohopv.supabase.co.attacker.invalid",
    "https://rvmrcmxktkfjaknohopv.supabase.co/other",
    "https://rvmrcmxktkfjaknohopv.supabase.co?redirect=elsewhere",
    "https://user@rvmrcmxktkfjaknohopv.supabase.co",
  ]) {
    assertEquals(isAuthorizedSupabaseProjectUrl(value), false, value);
  }
});
