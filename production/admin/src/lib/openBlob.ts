// Opens an authenticated file (fetched as a Blob) in a new tab. The tab is
// opened before the fetch so popup blockers treat it as a user action.
export async function openBlob(load: () => Promise<Blob>): Promise<void> {
  const win = window.open('', '_blank');
  try {
    const blob = await load();
    const url = URL.createObjectURL(blob);
    if (win) win.location.href = url;
    else window.location.href = url;
    setTimeout(() => URL.revokeObjectURL(url), 60_000);
  } catch (e) {
    win?.close();
    throw e;
  }
}
