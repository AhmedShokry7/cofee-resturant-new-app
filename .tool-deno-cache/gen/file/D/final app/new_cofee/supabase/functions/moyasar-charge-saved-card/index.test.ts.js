import { savedCardAttemptId } from './index.ts';
Deno.test('concurrent saved-card submissions share one UUID, terminal failure permits a new attempt', async ()=>{
  const [first, duplicate, retry, other] = await Promise.all([
    savedCardAttemptId('user:order'),
    savedCardAttemptId('user:order'),
    savedCardAttemptId('user:order', 'failed-payment'),
    savedCardAttemptId('user:other-order')
  ]);
  if (first !== duplicate || first === retry || first === other) throw new Error('Unsafe attempt identity');
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(first)) throw new Error('Invalid UUID');
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9tb3lhc2FyLWNoYXJnZS1zYXZlZC1jYXJkL2luZGV4LnRlc3QudHMiXSwic291cmNlc0NvbnRlbnQiOlsiaW1wb3J0IHsgc2F2ZWRDYXJkQXR0ZW1wdElkIH0gZnJvbSAnLi9pbmRleC50cyc7XG5cbkRlbm8udGVzdCgnY29uY3VycmVudCBzYXZlZC1jYXJkIHN1Ym1pc3Npb25zIHNoYXJlIG9uZSBVVUlELCB0ZXJtaW5hbCBmYWlsdXJlIHBlcm1pdHMgYSBuZXcgYXR0ZW1wdCcsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgW2ZpcnN0LCBkdXBsaWNhdGUsIHJldHJ5LCBvdGhlcl0gPSBhd2FpdCBQcm9taXNlLmFsbChbXG4gICAgc2F2ZWRDYXJkQXR0ZW1wdElkKCd1c2VyOm9yZGVyJyksIHNhdmVkQ2FyZEF0dGVtcHRJZCgndXNlcjpvcmRlcicpLFxuICAgIHNhdmVkQ2FyZEF0dGVtcHRJZCgndXNlcjpvcmRlcicsICdmYWlsZWQtcGF5bWVudCcpLCBzYXZlZENhcmRBdHRlbXB0SWQoJ3VzZXI6b3RoZXItb3JkZXInKSxcbiAgXSk7XG4gIGlmIChmaXJzdCAhPT0gZHVwbGljYXRlIHx8IGZpcnN0ID09PSByZXRyeSB8fCBmaXJzdCA9PT0gb3RoZXIpIHRocm93IG5ldyBFcnJvcignVW5zYWZlIGF0dGVtcHQgaWRlbnRpdHknKTtcbiAgaWYgKCEvXlswLTlhLWZdezh9LVswLTlhLWZdezR9LTVbMC05YS1mXXszfS1bODlhYl1bMC05YS1mXXszfS1bMC05YS1mXXsxMn0kLy50ZXN0KGZpcnN0KSkgdGhyb3cgbmV3IEVycm9yKCdJbnZhbGlkIFVVSUQnKTtcbn0pO1xuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLFNBQVMsa0JBQWtCLFFBQVEsYUFBYTtBQUVoRCxLQUFLLElBQUksQ0FBQyw0RkFBNEY7RUFDcEcsTUFBTSxDQUFDLE9BQU8sV0FBVyxPQUFPLE1BQU0sR0FBRyxNQUFNLFFBQVEsR0FBRyxDQUFDO0lBQ3pELG1CQUFtQjtJQUFlLG1CQUFtQjtJQUNyRCxtQkFBbUIsY0FBYztJQUFtQixtQkFBbUI7R0FDeEU7RUFDRCxJQUFJLFVBQVUsYUFBYSxVQUFVLFNBQVMsVUFBVSxPQUFPLE1BQU0sSUFBSSxNQUFNO0VBQy9FLElBQUksQ0FBQyx3RUFBd0UsSUFBSSxDQUFDLFFBQVEsTUFBTSxJQUFJLE1BQU07QUFDNUcifQ==
// denoCacheMetadata=13678443908545963622,5680323765724709157