// Copyright 2018-2026 the Deno authors. MIT license.
// This module is browser compatible.
import { equal } from "./equal.ts";
import { buildMessage } from "jsr:@std/internal@^1.0.12/build-message";
import { diff } from "jsr:@std/internal@^1.0.12/diff";
import { diffStr } from "jsr:@std/internal@^1.0.12/diff-str";
import { format } from "jsr:@std/internal@^1.0.12/format";
import { AssertionError } from "./assertion_error.ts";
/**
 * Make an assertion that `actual` and `expected` are equal, deeply. If not
 * deeply equal, then throw.
 *
 * Type parameter can be specified to ensure values under comparison have the
 * same type.
 *
 * Note: This function is based on value equality, but for some cases (such as
 * data that can only be read asynchronously or function properties) value
 * equality is not possible to determine. In such cases, reference equality is
 * used instead, which may cause false negatives for objects such as `Blob`s or
 * `Request`s.
 *
 * @example Usage
 * ```ts ignore
 * import { assertEquals } from "@std/assert";
 *
 * assertEquals("world", "world"); // Doesn't throw
 * assertEquals("hello", "world"); // Throws
 * ```
 * @example Compare `Blob` objects
 * ```ts ignore
 * import { assertEquals } from "@std/assert";
 *
 * const bytes1 = await new Blob(["foo"]).bytes();
 * const bytes2 = await new Blob(["foo"]).bytes();
 *
 * assertEquals(bytes1, bytes2);
 * ```
 *
 * @typeParam T The type of the values to compare. This is usually inferred.
 * @param actual The actual value to compare.
 * @param expected The expected value to compare.
 * @param msg The optional message to display if the assertion fails.
 */ export function assertEquals(actual, expected, msg) {
  if (equal(actual, expected)) {
    return;
  }
  const msgSuffix = msg ? `: ${msg}` : ".";
  let message = `Values are not equal${msgSuffix}`;
  const actualString = format(actual);
  const expectedString = format(expected);
  const stringDiff = typeof actual === "string" && typeof expected === "string";
  const diffResult = stringDiff ? diffStr(actual, expected) : diff(actualString.split("\n"), expectedString.split("\n"));
  const diffMsg = buildMessage(diffResult, {
    stringDiff
  }, arguments[3]).join("\n");
  message = `${message}\n${diffMsg}`;
  throw new AssertionError(message);
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImh0dHBzOi8vanNyLmlvL0BzdGQvYXNzZXJ0LzEuMC4xOS9lcXVhbHMudHMiXSwic291cmNlc0NvbnRlbnQiOlsiLy8gQ29weXJpZ2h0IDIwMTgtMjAyNiB0aGUgRGVubyBhdXRob3JzLiBNSVQgbGljZW5zZS5cbi8vIFRoaXMgbW9kdWxlIGlzIGJyb3dzZXIgY29tcGF0aWJsZS5cbmltcG9ydCB7IGVxdWFsIH0gZnJvbSBcIi4vZXF1YWwudHNcIjtcbmltcG9ydCB7IGJ1aWxkTWVzc2FnZSB9IGZyb20gXCJqc3I6QHN0ZC9pbnRlcm5hbEBeMS4wLjEyL2J1aWxkLW1lc3NhZ2VcIjtcbmltcG9ydCB7IGRpZmYgfSBmcm9tIFwianNyOkBzdGQvaW50ZXJuYWxAXjEuMC4xMi9kaWZmXCI7XG5pbXBvcnQgeyBkaWZmU3RyIH0gZnJvbSBcImpzcjpAc3RkL2ludGVybmFsQF4xLjAuMTIvZGlmZi1zdHJcIjtcbmltcG9ydCB7IGZvcm1hdCB9IGZyb20gXCJqc3I6QHN0ZC9pbnRlcm5hbEBeMS4wLjEyL2Zvcm1hdFwiO1xuXG5pbXBvcnQgeyBBc3NlcnRpb25FcnJvciB9IGZyb20gXCIuL2Fzc2VydGlvbl9lcnJvci50c1wiO1xuXG4vKipcbiAqIE1ha2UgYW4gYXNzZXJ0aW9uIHRoYXQgYGFjdHVhbGAgYW5kIGBleHBlY3RlZGAgYXJlIGVxdWFsLCBkZWVwbHkuIElmIG5vdFxuICogZGVlcGx5IGVxdWFsLCB0aGVuIHRocm93LlxuICpcbiAqIFR5cGUgcGFyYW1ldGVyIGNhbiBiZSBzcGVjaWZpZWQgdG8gZW5zdXJlIHZhbHVlcyB1bmRlciBjb21wYXJpc29uIGhhdmUgdGhlXG4gKiBzYW1lIHR5cGUuXG4gKlxuICogTm90ZTogVGhpcyBmdW5jdGlvbiBpcyBiYXNlZCBvbiB2YWx1ZSBlcXVhbGl0eSwgYnV0IGZvciBzb21lIGNhc2VzIChzdWNoIGFzXG4gKiBkYXRhIHRoYXQgY2FuIG9ubHkgYmUgcmVhZCBhc3luY2hyb25vdXNseSBvciBmdW5jdGlvbiBwcm9wZXJ0aWVzKSB2YWx1ZVxuICogZXF1YWxpdHkgaXMgbm90IHBvc3NpYmxlIHRvIGRldGVybWluZS4gSW4gc3VjaCBjYXNlcywgcmVmZXJlbmNlIGVxdWFsaXR5IGlzXG4gKiB1c2VkIGluc3RlYWQsIHdoaWNoIG1heSBjYXVzZSBmYWxzZSBuZWdhdGl2ZXMgZm9yIG9iamVjdHMgc3VjaCBhcyBgQmxvYmBzIG9yXG4gKiBgUmVxdWVzdGBzLlxuICpcbiAqIEBleGFtcGxlIFVzYWdlXG4gKiBgYGB0cyBpZ25vcmVcbiAqIGltcG9ydCB7IGFzc2VydEVxdWFscyB9IGZyb20gXCJAc3RkL2Fzc2VydFwiO1xuICpcbiAqIGFzc2VydEVxdWFscyhcIndvcmxkXCIsIFwid29ybGRcIik7IC8vIERvZXNuJ3QgdGhyb3dcbiAqIGFzc2VydEVxdWFscyhcImhlbGxvXCIsIFwid29ybGRcIik7IC8vIFRocm93c1xuICogYGBgXG4gKiBAZXhhbXBsZSBDb21wYXJlIGBCbG9iYCBvYmplY3RzXG4gKiBgYGB0cyBpZ25vcmVcbiAqIGltcG9ydCB7IGFzc2VydEVxdWFscyB9IGZyb20gXCJAc3RkL2Fzc2VydFwiO1xuICpcbiAqIGNvbnN0IGJ5dGVzMSA9IGF3YWl0IG5ldyBCbG9iKFtcImZvb1wiXSkuYnl0ZXMoKTtcbiAqIGNvbnN0IGJ5dGVzMiA9IGF3YWl0IG5ldyBCbG9iKFtcImZvb1wiXSkuYnl0ZXMoKTtcbiAqXG4gKiBhc3NlcnRFcXVhbHMoYnl0ZXMxLCBieXRlczIpO1xuICogYGBgXG4gKlxuICogQHR5cGVQYXJhbSBUIFRoZSB0eXBlIG9mIHRoZSB2YWx1ZXMgdG8gY29tcGFyZS4gVGhpcyBpcyB1c3VhbGx5IGluZmVycmVkLlxuICogQHBhcmFtIGFjdHVhbCBUaGUgYWN0dWFsIHZhbHVlIHRvIGNvbXBhcmUuXG4gKiBAcGFyYW0gZXhwZWN0ZWQgVGhlIGV4cGVjdGVkIHZhbHVlIHRvIGNvbXBhcmUuXG4gKiBAcGFyYW0gbXNnIFRoZSBvcHRpb25hbCBtZXNzYWdlIHRvIGRpc3BsYXkgaWYgdGhlIGFzc2VydGlvbiBmYWlscy5cbiAqL1xuZXhwb3J0IGZ1bmN0aW9uIGFzc2VydEVxdWFsczxUPihcbiAgYWN0dWFsOiBULFxuICBleHBlY3RlZDogVCxcbiAgbXNnPzogc3RyaW5nLFxuKSB7XG4gIGlmIChlcXVhbChhY3R1YWwsIGV4cGVjdGVkKSkge1xuICAgIHJldHVybjtcbiAgfVxuICBjb25zdCBtc2dTdWZmaXggPSBtc2cgPyBgOiAke21zZ31gIDogXCIuXCI7XG4gIGxldCBtZXNzYWdlID0gYFZhbHVlcyBhcmUgbm90IGVxdWFsJHttc2dTdWZmaXh9YDtcblxuICBjb25zdCBhY3R1YWxTdHJpbmcgPSBmb3JtYXQoYWN0dWFsKTtcbiAgY29uc3QgZXhwZWN0ZWRTdHJpbmcgPSBmb3JtYXQoZXhwZWN0ZWQpO1xuICBjb25zdCBzdHJpbmdEaWZmID0gKHR5cGVvZiBhY3R1YWwgPT09IFwic3RyaW5nXCIpICYmXG4gICAgKHR5cGVvZiBleHBlY3RlZCA9PT0gXCJzdHJpbmdcIik7XG4gIGNvbnN0IGRpZmZSZXN1bHQgPSBzdHJpbmdEaWZmXG4gICAgPyBkaWZmU3RyKGFjdHVhbCBhcyBzdHJpbmcsIGV4cGVjdGVkIGFzIHN0cmluZylcbiAgICA6IGRpZmYoYWN0dWFsU3RyaW5nLnNwbGl0KFwiXFxuXCIpLCBleHBlY3RlZFN0cmluZy5zcGxpdChcIlxcblwiKSk7XG4gIGNvbnN0IGRpZmZNc2cgPSBidWlsZE1lc3NhZ2UoZGlmZlJlc3VsdCwgeyBzdHJpbmdEaWZmIH0sIGFyZ3VtZW50c1szXSlcbiAgICAuam9pbihcIlxcblwiKTtcbiAgbWVzc2FnZSA9IGAke21lc3NhZ2V9XFxuJHtkaWZmTXNnfWA7XG4gIHRocm93IG5ldyBBc3NlcnRpb25FcnJvcihtZXNzYWdlKTtcbn1cbiJdLCJuYW1lcyI6W10sIm1hcHBpbmdzIjoiQUFBQSxxREFBcUQ7QUFDckQscUNBQXFDO0FBQ3JDLFNBQVMsS0FBSyxRQUFRLGFBQWE7QUFDbkMsU0FBUyxZQUFZLFFBQVEsMENBQTBDO0FBQ3ZFLFNBQVMsSUFBSSxRQUFRLGlDQUFpQztBQUN0RCxTQUFTLE9BQU8sUUFBUSxxQ0FBcUM7QUFDN0QsU0FBUyxNQUFNLFFBQVEsbUNBQW1DO0FBRTFELFNBQVMsY0FBYyxRQUFRLHVCQUF1QjtBQUV0RDs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7OztDQWtDQyxHQUNELE9BQU8sU0FBUyxhQUNkLE1BQVMsRUFDVCxRQUFXLEVBQ1gsR0FBWTtFQUVaLElBQUksTUFBTSxRQUFRLFdBQVc7SUFDM0I7RUFDRjtFQUNBLE1BQU0sWUFBWSxNQUFNLENBQUMsRUFBRSxFQUFFLEtBQUssR0FBRztFQUNyQyxJQUFJLFVBQVUsQ0FBQyxvQkFBb0IsRUFBRSxXQUFXO0VBRWhELE1BQU0sZUFBZSxPQUFPO0VBQzVCLE1BQU0saUJBQWlCLE9BQU87RUFDOUIsTUFBTSxhQUFhLEFBQUMsT0FBTyxXQUFXLFlBQ25DLE9BQU8sYUFBYTtFQUN2QixNQUFNLGFBQWEsYUFDZixRQUFRLFFBQWtCLFlBQzFCLEtBQUssYUFBYSxLQUFLLENBQUMsT0FBTyxlQUFlLEtBQUssQ0FBQztFQUN4RCxNQUFNLFVBQVUsYUFBYSxZQUFZO0lBQUU7RUFBVyxHQUFHLFNBQVMsQ0FBQyxFQUFFLEVBQ2xFLElBQUksQ0FBQztFQUNSLFVBQVUsR0FBRyxRQUFRLEVBQUUsRUFBRSxTQUFTO0VBQ2xDLE1BQU0sSUFBSSxlQUFlO0FBQzNCIn0=
// denoCacheMetadata=6493958044183008579,16218902343733290303