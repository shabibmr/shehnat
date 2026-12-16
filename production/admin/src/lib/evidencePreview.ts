// Only authenticated, bounded PDF/JPEG/PNG bytes may become a preview URL.
const MAX_BYTES = 5 * 1024 * 1024;
export async function validatePreview(blob: Blob, expectedMime: string): Promise<Blob> {
  if (blob.type !== expectedMime || blob.size < 1 || blob.size > MAX_BYTES) throw new Error('Invalid evidence response');
  const b = new Uint8Array(await blob.slice(0, 8).arrayBuffer());
  const signatures: Record<string, number[]> = {
    'application/pdf': [37, 80, 68, 70, 45],
    'image/jpeg': [255, 216, 255],
    'image/png': [137, 80, 78, 71, 13, 10, 26, 10],
  };
  const signature = signatures[expectedMime];
  if (!signature || !signature.every((value, index) => b[index] === value)) throw new Error('Invalid evidence bytes');
  return blob;
}
