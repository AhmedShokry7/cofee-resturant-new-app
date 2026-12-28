// Names and shape only; no credential values.
import fs from 'node:fs';
const passwords=[];
for (const file of ['.env', '.env copy']) {
  const text = fs.readFileSync(file, 'utf8');
  for (const name of ['SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY', 'PASSWORD']) {
    const line = text.split(/\r?\n/).find(x => x.startsWith(`${name}=`));
    const value = line?.slice(name.length + 1).trim().replace(/^(['"])(.*)\1$/, '$2') || '';
    if(name==='PASSWORD')passwords.push(value);
    console.log(JSON.stringify({file, name, present: value.length > 0, length: value.length,
      publishable_prefix: value.startsWith('sb_publishable_'), jwt_prefix: value.startsWith('eyJ'),
      has_whitespace: /\s/.test(value)}));
  }
}
console.log(JSON.stringify({destination_password_matches_source:passwords.length===2&&passwords[0]===passwords[1]}));
