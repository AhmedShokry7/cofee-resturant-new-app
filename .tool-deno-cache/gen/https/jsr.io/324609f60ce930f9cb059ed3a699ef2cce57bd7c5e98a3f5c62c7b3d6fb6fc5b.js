// Copyright 2018-2026 the Deno authors. MIT license.
// This module is browser compatible.
import { diff } from "./diff.ts";
/**
 * Unescape invisible characters.
 *
 * @see {@link https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/String#escape_sequences}
 *
 * @param string String to unescape.
 *
 * @returns Unescaped string.
 *
 * @example Usage
 * ```ts
 * import { unescape } from "@std/internal/diff-str";
 * import { assertEquals } from "@std/assert";
 *
 * assertEquals(unescape("Hello\nWorld"), "Hello\\n\nWorld");
 * ```
 */ export function unescape(string) {
  return string.replaceAll("\\", "\\\\").replaceAll("\b", "\\b").replaceAll("\f", "\\f").replaceAll("\t", "\\t").replaceAll("\v", "\\v")// This does not remove line breaks
  .replaceAll(/\r\n|\r|\n/g, (str)=>str === "\r" ? "\\r" : str === "\n" ? "\\n\n" : "\\r\\n\r\n");
}
const WHITESPACE_SYMBOLS_REGEXP = /((?:\\[bftv]|[^\S\r\n])+|\\[rn\\]|[()[\]{}'"\r\n]|\b)/;
/**
 * Tokenizes a string into an array of tokens.
 *
 * @param string The string to tokenize.
 * @param wordDiff If true, performs word-based tokenization. Default is false.
 *
 * @returns An array of tokens.
 *
 * @example Usage
 * ```ts
 * import { tokenize } from "@std/internal/diff-str";
 * import { assertEquals } from "@std/assert";
 *
 * assertEquals(tokenize("Hello\nWorld"), ["Hello\n", "World"]);
 * ```
 */ export function tokenize(string, wordDiff = false) {
  if (wordDiff) {
    return string.split(WHITESPACE_SYMBOLS_REGEXP).filter((token)=>token);
  }
  const tokens = [];
  const lines = string.split(/(\n|\r\n)/).filter((line)=>line);
  for (const [i, line] of lines.entries()){
    if (i % 2) {
      tokens[tokens.length - 1] += line;
    } else {
      tokens.push(line);
    }
  }
  return tokens;
}
/**
 * Create details by filtering relevant word-diff for current line and merge
 * "space-diff" if surrounded by word-diff for cleaner displays.
 *
 * @param line Current line
 * @param tokens Word-diff tokens
 *
 * @returns Array of diff results.
 *
 * @example Usage
 * ```ts
 * import { createDetails } from "@std/internal/diff-str";
 * import { assertEquals } from "@std/assert";
 *
 * const tokens = [
 *   { type: "added", value: "a" },
 *   { type: "removed", value: "b" },
 *   { type: "common", value: "c" },
 * ] as const;
 * assertEquals(
 *   createDetails({ type: "added", value: "a" }, [...tokens]),
 *   [{ type: "added", value: "a" }, { type: "common", value: "c" }]
 * );
 * ```
 */ export function createDetails(line, tokens) {
  return tokens.filter(({ type })=>type === line.type || type === "common").map((result, i, t)=>{
    const token = t[i - 1];
    if (result.type === "common" && token && token.type === t[i + 1]?.type && /\s+/.test(result.value)) {
      return {
        ...result,
        type: token.type
      };
    }
    return result;
  });
}
const NON_WHITESPACE_REGEXP = /\S/;
/**
 * Renders the differences between the actual and expected strings. Partially
 * inspired from {@link https://github.com/kpdecker/jsdiff}.
 *
 * @param A Actual string
 * @param B Expected string
 *
 * @returns Array of diff results.
 *
 * @example Usage
 * ```ts
 * import { diffStr } from "@std/internal/diff-str";
 * import { assertEquals } from "@std/assert";
 *
 * assertEquals(diffStr("Hello!", "Hello"), [
 *   {
 *     type: "removed",
 *     value: "Hello!\n",
 *     details: [
 *       { type: "common", value: "Hello" },
 *       { type: "removed", value: "!" },
 *       { type: "common", value: "\n" }
 *     ]
 *   },
 *   {
 *     type: "added",
 *     value: "Hello\n",
 *     details: [
 *       { type: "common", value: "Hello" },
 *       { type: "common", value: "\n" }
 *     ]
 *   }
 * ]);
 * ```
 */ export function diffStr(A, B) {
  // Compute multi-line diff
  const diffResult = diff(tokenize(`${unescape(A)}\n`), tokenize(`${unescape(B)}\n`));
  const added = [];
  const removed = [];
  for (const result of diffResult){
    if (result.type === "added") {
      added.push(result);
    }
    if (result.type === "removed") {
      removed.push(result);
    }
  }
  // Compute word-diff
  const hasMoreRemovedLines = added.length < removed.length;
  const aLines = hasMoreRemovedLines ? added : removed;
  const bLines = hasMoreRemovedLines ? removed : added;
  let bIdx = 0;
  for (const a of aLines){
    let tokens = [];
    let b;
    const aTokens = tokenize(a.value, true);
    // Search another diff line with at least one common token
    while(bIdx < bLines.length){
      b = bLines[bIdx++];
      const bTokens = tokenize(b.value, true);
      tokens = hasMoreRemovedLines ? diff(bTokens, aTokens) : diff(aTokens, bTokens);
      if (tokens.some(({ type, value })=>type === "common" && NON_WHITESPACE_REGEXP.test(value))) {
        break;
      }
    }
    // Register word-diff details
    a.details = createDetails(a, tokens);
    if (b) {
      b.details = createDetails(b, tokens);
    }
  }
  return diffResult;
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImh0dHBzOi8vanNyLmlvL0BzdGQvaW50ZXJuYWwvMS4wLjE0L2RpZmZfc3RyLnRzIl0sInNvdXJjZXNDb250ZW50IjpbIi8vIENvcHlyaWdodCAyMDE4LTIwMjYgdGhlIERlbm8gYXV0aG9ycy4gTUlUIGxpY2Vuc2UuXG4vLyBUaGlzIG1vZHVsZSBpcyBicm93c2VyIGNvbXBhdGlibGUuXG5cbmltcG9ydCB0eXBlIHsgQ2hhbmdlZERpZmZSZXN1bHQsIERpZmZSZXN1bHQgfSBmcm9tIFwiLi90eXBlcy50c1wiO1xuaW1wb3J0IHsgZGlmZiB9IGZyb20gXCIuL2RpZmYudHNcIjtcblxuLyoqXG4gKiBVbmVzY2FwZSBpbnZpc2libGUgY2hhcmFjdGVycy5cbiAqXG4gKiBAc2VlIHtAbGluayBodHRwczovL2RldmVsb3Blci5tb3ppbGxhLm9yZy9lbi1VUy9kb2NzL1dlYi9KYXZhU2NyaXB0L1JlZmVyZW5jZS9HbG9iYWxfT2JqZWN0cy9TdHJpbmcjZXNjYXBlX3NlcXVlbmNlc31cbiAqXG4gKiBAcGFyYW0gc3RyaW5nIFN0cmluZyB0byB1bmVzY2FwZS5cbiAqXG4gKiBAcmV0dXJucyBVbmVzY2FwZWQgc3RyaW5nLlxuICpcbiAqIEBleGFtcGxlIFVzYWdlXG4gKiBgYGB0c1xuICogaW1wb3J0IHsgdW5lc2NhcGUgfSBmcm9tIFwiQHN0ZC9pbnRlcm5hbC9kaWZmLXN0clwiO1xuICogaW1wb3J0IHsgYXNzZXJ0RXF1YWxzIH0gZnJvbSBcIkBzdGQvYXNzZXJ0XCI7XG4gKlxuICogYXNzZXJ0RXF1YWxzKHVuZXNjYXBlKFwiSGVsbG9cXG5Xb3JsZFwiKSwgXCJIZWxsb1xcXFxuXFxuV29ybGRcIik7XG4gKiBgYGBcbiAqL1xuZXhwb3J0IGZ1bmN0aW9uIHVuZXNjYXBlKHN0cmluZzogc3RyaW5nKTogc3RyaW5nIHtcbiAgcmV0dXJuIHN0cmluZ1xuICAgIC5yZXBsYWNlQWxsKFwiXFxcXFwiLCBcIlxcXFxcXFxcXCIpXG4gICAgLnJlcGxhY2VBbGwoXCJcXGJcIiwgXCJcXFxcYlwiKVxuICAgIC5yZXBsYWNlQWxsKFwiXFxmXCIsIFwiXFxcXGZcIilcbiAgICAucmVwbGFjZUFsbChcIlxcdFwiLCBcIlxcXFx0XCIpXG4gICAgLnJlcGxhY2VBbGwoXCJcXHZcIiwgXCJcXFxcdlwiKVxuICAgIC8vIFRoaXMgZG9lcyBub3QgcmVtb3ZlIGxpbmUgYnJlYWtzXG4gICAgLnJlcGxhY2VBbGwoXG4gICAgICAvXFxyXFxufFxccnxcXG4vZyxcbiAgICAgIChzdHIpID0+IHN0ciA9PT0gXCJcXHJcIiA/IFwiXFxcXHJcIiA6IHN0ciA9PT0gXCJcXG5cIiA/IFwiXFxcXG5cXG5cIiA6IFwiXFxcXHJcXFxcblxcclxcblwiLFxuICAgICk7XG59XG5cbmNvbnN0IFdISVRFU1BBQ0VfU1lNQk9MU19SRUdFWFAgPVxuICAvKCg/OlxcXFxbYmZ0dl18W15cXFNcXHJcXG5dKSt8XFxcXFtyblxcXFxdfFsoKVtcXF17fSdcIlxcclxcbl18XFxiKS87XG5cbi8qKlxuICogVG9rZW5pemVzIGEgc3RyaW5nIGludG8gYW4gYXJyYXkgb2YgdG9rZW5zLlxuICpcbiAqIEBwYXJhbSBzdHJpbmcgVGhlIHN0cmluZyB0byB0b2tlbml6ZS5cbiAqIEBwYXJhbSB3b3JkRGlmZiBJZiB0cnVlLCBwZXJmb3JtcyB3b3JkLWJhc2VkIHRva2VuaXphdGlvbi4gRGVmYXVsdCBpcyBmYWxzZS5cbiAqXG4gKiBAcmV0dXJucyBBbiBhcnJheSBvZiB0b2tlbnMuXG4gKlxuICogQGV4YW1wbGUgVXNhZ2VcbiAqIGBgYHRzXG4gKiBpbXBvcnQgeyB0b2tlbml6ZSB9IGZyb20gXCJAc3RkL2ludGVybmFsL2RpZmYtc3RyXCI7XG4gKiBpbXBvcnQgeyBhc3NlcnRFcXVhbHMgfSBmcm9tIFwiQHN0ZC9hc3NlcnRcIjtcbiAqXG4gKiBhc3NlcnRFcXVhbHModG9rZW5pemUoXCJIZWxsb1xcbldvcmxkXCIpLCBbXCJIZWxsb1xcblwiLCBcIldvcmxkXCJdKTtcbiAqIGBgYFxuICovXG5leHBvcnQgZnVuY3Rpb24gdG9rZW5pemUoc3RyaW5nOiBzdHJpbmcsIHdvcmREaWZmID0gZmFsc2UpOiBzdHJpbmdbXSB7XG4gIGlmICh3b3JkRGlmZikge1xuICAgIHJldHVybiBzdHJpbmdcbiAgICAgIC5zcGxpdChXSElURVNQQUNFX1NZTUJPTFNfUkVHRVhQKVxuICAgICAgLmZpbHRlcigodG9rZW4pID0+IHRva2VuKTtcbiAgfVxuICBjb25zdCB0b2tlbnM6IHN0cmluZ1tdID0gW107XG4gIGNvbnN0IGxpbmVzID0gc3RyaW5nLnNwbGl0KC8oXFxufFxcclxcbikvKS5maWx0ZXIoKGxpbmUpID0+IGxpbmUpO1xuXG4gIGZvciAoY29uc3QgW2ksIGxpbmVdIG9mIGxpbmVzLmVudHJpZXMoKSkge1xuICAgIGlmIChpICUgMikge1xuICAgICAgdG9rZW5zW3Rva2Vucy5sZW5ndGggLSAxXSArPSBsaW5lO1xuICAgIH0gZWxzZSB7XG4gICAgICB0b2tlbnMucHVzaChsaW5lKTtcbiAgICB9XG4gIH1cbiAgcmV0dXJuIHRva2Vucztcbn1cblxuLyoqXG4gKiBDcmVhdGUgZGV0YWlscyBieSBmaWx0ZXJpbmcgcmVsZXZhbnQgd29yZC1kaWZmIGZvciBjdXJyZW50IGxpbmUgYW5kIG1lcmdlXG4gKiBcInNwYWNlLWRpZmZcIiBpZiBzdXJyb3VuZGVkIGJ5IHdvcmQtZGlmZiBmb3IgY2xlYW5lciBkaXNwbGF5cy5cbiAqXG4gKiBAcGFyYW0gbGluZSBDdXJyZW50IGxpbmVcbiAqIEBwYXJhbSB0b2tlbnMgV29yZC1kaWZmIHRva2Vuc1xuICpcbiAqIEByZXR1cm5zIEFycmF5IG9mIGRpZmYgcmVzdWx0cy5cbiAqXG4gKiBAZXhhbXBsZSBVc2FnZVxuICogYGBgdHNcbiAqIGltcG9ydCB7IGNyZWF0ZURldGFpbHMgfSBmcm9tIFwiQHN0ZC9pbnRlcm5hbC9kaWZmLXN0clwiO1xuICogaW1wb3J0IHsgYXNzZXJ0RXF1YWxzIH0gZnJvbSBcIkBzdGQvYXNzZXJ0XCI7XG4gKlxuICogY29uc3QgdG9rZW5zID0gW1xuICogICB7IHR5cGU6IFwiYWRkZWRcIiwgdmFsdWU6IFwiYVwiIH0sXG4gKiAgIHsgdHlwZTogXCJyZW1vdmVkXCIsIHZhbHVlOiBcImJcIiB9LFxuICogICB7IHR5cGU6IFwiY29tbW9uXCIsIHZhbHVlOiBcImNcIiB9LFxuICogXSBhcyBjb25zdDtcbiAqIGFzc2VydEVxdWFscyhcbiAqICAgY3JlYXRlRGV0YWlscyh7IHR5cGU6IFwiYWRkZWRcIiwgdmFsdWU6IFwiYVwiIH0sIFsuLi50b2tlbnNdKSxcbiAqICAgW3sgdHlwZTogXCJhZGRlZFwiLCB2YWx1ZTogXCJhXCIgfSwgeyB0eXBlOiBcImNvbW1vblwiLCB2YWx1ZTogXCJjXCIgfV1cbiAqICk7XG4gKiBgYGBcbiAqL1xuZXhwb3J0IGZ1bmN0aW9uIGNyZWF0ZURldGFpbHMoXG4gIGxpbmU6IERpZmZSZXN1bHQ8c3RyaW5nPixcbiAgdG9rZW5zOiBEaWZmUmVzdWx0PHN0cmluZz5bXSxcbik6IERpZmZSZXN1bHQ8c3RyaW5nPltdIHtcbiAgcmV0dXJuIHRva2Vucy5maWx0ZXIoKHsgdHlwZSB9KSA9PiB0eXBlID09PSBsaW5lLnR5cGUgfHwgdHlwZSA9PT0gXCJjb21tb25cIilcbiAgICAubWFwKChyZXN1bHQsIGksIHQpID0+IHtcbiAgICAgIGNvbnN0IHRva2VuID0gdFtpIC0gMV07XG4gICAgICBpZiAoXG4gICAgICAgIChyZXN1bHQudHlwZSA9PT0gXCJjb21tb25cIikgJiYgdG9rZW4gJiZcbiAgICAgICAgKHRva2VuLnR5cGUgPT09IHRbaSArIDFdPy50eXBlKSAmJiAvXFxzKy8udGVzdChyZXN1bHQudmFsdWUpXG4gICAgICApIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICAuLi5yZXN1bHQsXG4gICAgICAgICAgdHlwZTogdG9rZW4udHlwZSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIHJldHVybiByZXN1bHQ7XG4gICAgfSk7XG59XG5cbmNvbnN0IE5PTl9XSElURVNQQUNFX1JFR0VYUCA9IC9cXFMvO1xuXG4vKipcbiAqIFJlbmRlcnMgdGhlIGRpZmZlcmVuY2VzIGJldHdlZW4gdGhlIGFjdHVhbCBhbmQgZXhwZWN0ZWQgc3RyaW5ncy4gUGFydGlhbGx5XG4gKiBpbnNwaXJlZCBmcm9tIHtAbGluayBodHRwczovL2dpdGh1Yi5jb20va3BkZWNrZXIvanNkaWZmfS5cbiAqXG4gKiBAcGFyYW0gQSBBY3R1YWwgc3RyaW5nXG4gKiBAcGFyYW0gQiBFeHBlY3RlZCBzdHJpbmdcbiAqXG4gKiBAcmV0dXJucyBBcnJheSBvZiBkaWZmIHJlc3VsdHMuXG4gKlxuICogQGV4YW1wbGUgVXNhZ2VcbiAqIGBgYHRzXG4gKiBpbXBvcnQgeyBkaWZmU3RyIH0gZnJvbSBcIkBzdGQvaW50ZXJuYWwvZGlmZi1zdHJcIjtcbiAqIGltcG9ydCB7IGFzc2VydEVxdWFscyB9IGZyb20gXCJAc3RkL2Fzc2VydFwiO1xuICpcbiAqIGFzc2VydEVxdWFscyhkaWZmU3RyKFwiSGVsbG8hXCIsIFwiSGVsbG9cIiksIFtcbiAqICAge1xuICogICAgIHR5cGU6IFwicmVtb3ZlZFwiLFxuICogICAgIHZhbHVlOiBcIkhlbGxvIVxcblwiLFxuICogICAgIGRldGFpbHM6IFtcbiAqICAgICAgIHsgdHlwZTogXCJjb21tb25cIiwgdmFsdWU6IFwiSGVsbG9cIiB9LFxuICogICAgICAgeyB0eXBlOiBcInJlbW92ZWRcIiwgdmFsdWU6IFwiIVwiIH0sXG4gKiAgICAgICB7IHR5cGU6IFwiY29tbW9uXCIsIHZhbHVlOiBcIlxcblwiIH1cbiAqICAgICBdXG4gKiAgIH0sXG4gKiAgIHtcbiAqICAgICB0eXBlOiBcImFkZGVkXCIsXG4gKiAgICAgdmFsdWU6IFwiSGVsbG9cXG5cIixcbiAqICAgICBkZXRhaWxzOiBbXG4gKiAgICAgICB7IHR5cGU6IFwiY29tbW9uXCIsIHZhbHVlOiBcIkhlbGxvXCIgfSxcbiAqICAgICAgIHsgdHlwZTogXCJjb21tb25cIiwgdmFsdWU6IFwiXFxuXCIgfVxuICogICAgIF1cbiAqICAgfVxuICogXSk7XG4gKiBgYGBcbiAqL1xuZXhwb3J0IGZ1bmN0aW9uIGRpZmZTdHIoQTogc3RyaW5nLCBCOiBzdHJpbmcpOiBEaWZmUmVzdWx0PHN0cmluZz5bXSB7XG4gIC8vIENvbXB1dGUgbXVsdGktbGluZSBkaWZmXG4gIGNvbnN0IGRpZmZSZXN1bHQgPSBkaWZmKFxuICAgIHRva2VuaXplKGAke3VuZXNjYXBlKEEpfVxcbmApLFxuICAgIHRva2VuaXplKGAke3VuZXNjYXBlKEIpfVxcbmApLFxuICApO1xuXG4gIGNvbnN0IGFkZGVkID0gW107XG4gIGNvbnN0IHJlbW92ZWQgPSBbXTtcbiAgZm9yIChjb25zdCByZXN1bHQgb2YgZGlmZlJlc3VsdCkge1xuICAgIGlmIChyZXN1bHQudHlwZSA9PT0gXCJhZGRlZFwiKSB7XG4gICAgICBhZGRlZC5wdXNoKHJlc3VsdCk7XG4gICAgfVxuICAgIGlmIChyZXN1bHQudHlwZSA9PT0gXCJyZW1vdmVkXCIpIHtcbiAgICAgIHJlbW92ZWQucHVzaChyZXN1bHQpO1xuICAgIH1cbiAgfVxuXG4gIC8vIENvbXB1dGUgd29yZC1kaWZmXG4gIGNvbnN0IGhhc01vcmVSZW1vdmVkTGluZXMgPSBhZGRlZC5sZW5ndGggPCByZW1vdmVkLmxlbmd0aDtcbiAgY29uc3QgYUxpbmVzID0gaGFzTW9yZVJlbW92ZWRMaW5lcyA/IGFkZGVkIDogcmVtb3ZlZDtcbiAgY29uc3QgYkxpbmVzID0gaGFzTW9yZVJlbW92ZWRMaW5lcyA/IHJlbW92ZWQgOiBhZGRlZDtcbiAgbGV0IGJJZHggPSAwO1xuICBmb3IgKGNvbnN0IGEgb2YgYUxpbmVzKSB7XG4gICAgbGV0IHRva2VucyA9IFtdIGFzIEFycmF5PERpZmZSZXN1bHQ8c3RyaW5nPj47XG4gICAgbGV0IGI6IHVuZGVmaW5lZCB8IENoYW5nZWREaWZmUmVzdWx0PHN0cmluZz47XG4gICAgY29uc3QgYVRva2VucyA9IHRva2VuaXplKGEudmFsdWUsIHRydWUpO1xuICAgIC8vIFNlYXJjaCBhbm90aGVyIGRpZmYgbGluZSB3aXRoIGF0IGxlYXN0IG9uZSBjb21tb24gdG9rZW5cbiAgICB3aGlsZSAoYklkeCA8IGJMaW5lcy5sZW5ndGgpIHtcbiAgICAgIGIgPSBiTGluZXNbYklkeCsrXTtcbiAgICAgIGNvbnN0IGJUb2tlbnMgPSB0b2tlbml6ZShiIS52YWx1ZSwgdHJ1ZSk7XG4gICAgICB0b2tlbnMgPSBoYXNNb3JlUmVtb3ZlZExpbmVzXG4gICAgICAgID8gZGlmZihiVG9rZW5zLCBhVG9rZW5zKVxuICAgICAgICA6IGRpZmYoYVRva2VucywgYlRva2Vucyk7XG4gICAgICBpZiAoXG4gICAgICAgIHRva2Vucy5zb21lKCh7IHR5cGUsIHZhbHVlIH0pID0+XG4gICAgICAgICAgdHlwZSA9PT0gXCJjb21tb25cIiAmJiBOT05fV0hJVEVTUEFDRV9SRUdFWFAudGVzdCh2YWx1ZSlcbiAgICAgICAgKVxuICAgICAgKSB7XG4gICAgICAgIGJyZWFrO1xuICAgICAgfVxuICAgIH1cbiAgICAvLyBSZWdpc3RlciB3b3JkLWRpZmYgZGV0YWlsc1xuICAgIGEuZGV0YWlscyA9IGNyZWF0ZURldGFpbHMoYSwgdG9rZW5zKTtcbiAgICBpZiAoYikge1xuICAgICAgYi5kZXRhaWxzID0gY3JlYXRlRGV0YWlscyhiLCB0b2tlbnMpO1xuICAgIH1cbiAgfVxuXG4gIHJldHVybiBkaWZmUmVzdWx0O1xufVxuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLHFEQUFxRDtBQUNyRCxxQ0FBcUM7QUFHckMsU0FBUyxJQUFJLFFBQVEsWUFBWTtBQUVqQzs7Ozs7Ozs7Ozs7Ozs7OztDQWdCQyxHQUNELE9BQU8sU0FBUyxTQUFTLE1BQWM7RUFDckMsT0FBTyxPQUNKLFVBQVUsQ0FBQyxNQUFNLFFBQ2pCLFVBQVUsQ0FBQyxNQUFNLE9BQ2pCLFVBQVUsQ0FBQyxNQUFNLE9BQ2pCLFVBQVUsQ0FBQyxNQUFNLE9BQ2pCLFVBQVUsQ0FBQyxNQUFNLE1BQ2xCLG1DQUFtQztHQUNsQyxVQUFVLENBQ1QsZUFDQSxDQUFDLE1BQVEsUUFBUSxPQUFPLFFBQVEsUUFBUSxPQUFPLFVBQVU7QUFFL0Q7QUFFQSxNQUFNLDRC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
// denoCacheMetadata=7811955680612578519,11489295240726209389