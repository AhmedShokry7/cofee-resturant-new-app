/** Extract statically named HR RPCs from each PostgREST rpc() first argument. */
export function scanHrRpcNames(source: string): string[] {
  const names = new Set<string>();
  for (const call of source.matchAll(/\.rpc\s*\(/g)) {
    const expressionStart = (call.index ?? 0) + call[0].length;
    let expressionEnd = expressionStart;
    let nesting = 0;
    let quote: "'" | '"' | null = null;
    let escaped = false;

    for (; expressionEnd < source.length; expressionEnd++) {
      const char = source[expressionEnd];
      if (quote) {
        if (escaped) escaped = false;
        else if (char === "\\") escaped = true;
        else if (char === quote) quote = null;
        continue;
      }
      if (char === "'" || char === '"') {
        quote = char;
      } else if (char === "(" || char === "[" || char === "{") {
        nesting++;
      } else if (char === ")" || char === "]" || char === "}") {
        if (char === ")" && nesting === 0) break;
        nesting--;
      } else if (char === "," && nesting === 0) {
        break;
      }
    }

    const firstArgument = source.slice(expressionStart, expressionEnd);
    for (
      const literal of firstArgument.matchAll(
        /(['"])((?:admin_hr_|hr_)[a-z0-9_]+)\1/g,
      )
    ) {
      names.add(literal[2]);
    }
  }
  return [...names].sort();
}
