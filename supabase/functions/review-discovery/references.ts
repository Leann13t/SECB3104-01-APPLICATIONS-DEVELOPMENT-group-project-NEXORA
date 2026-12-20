type Place = {
  title: string;
  latitude: number;
  longitude: number;
  user_id: string | null;
  image_url: string;
};

export function referencePhotos(rows: Place[], lat: number, lng: number,
                                owner: string, storage: string) {
  const seen = new Set<string>();
  return rows.flatMap((p) => {
    if (!Number.isFinite(p.latitude) || !Number.isFinite(p.longitude) ||
        p.user_id === owner || !p.image_url) return [];
    const official = p.user_id === null;
    const prefix = storage + (official ? "official/" : p.user_id + "/");
    if (!p.image_url.startsWith(prefix)) return [];
    if (official && !/^[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)$/i.test(p.image_url.slice(prefix.length))) return [];
    if (!official && !/^\d+\.jpg$/.test(p.image_url.slice(prefix.length))) return [];
    // Local approximation for short distances near the equator.
    const meters = Math.round(111195 * Math.hypot(p.latitude - lat,
      (p.longitude - lng) * Math.cos(lat * Math.PI / 180)));
    if (meters > (official ? 3000 : 150)) return [];
    return [{ ...p, meters, official }];
  }).sort((a, b) => Number(b.official) - Number(a.official) || a.meters - b.meters)
    .filter((p) => {
      if (seen.has(p.image_url)) return false;
      seen.add(p.image_url);
      return true;
    }).slice(0, 3);
}
