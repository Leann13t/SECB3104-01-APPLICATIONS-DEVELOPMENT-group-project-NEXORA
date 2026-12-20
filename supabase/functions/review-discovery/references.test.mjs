import test from "node:test";
import assert from "node:assert/strict";
import { referencePhotos } from "./references.ts";

const storage = "https://example.org/storage/v1/object/public/discoveries/";
const place = { title: "Example", latitude: 1.46, longitude: 103.75,
  user_id: "other", image_url: storage + "other/123.jpg" };
const select = rows => referencePhotos(rows, 1.46, 103.75, "me", storage);

test("only distinct nearby uploads from other contributors", () => {
  assert.deepEqual(select([place, place, { ...place, latitude: 1.47 },
    { ...place, user_id: "me", image_url: storage + "me/123.jpg" },
    { ...place, image_url: "https://example.net/photo.jpg" },
    { ...place, image_url: storage + "other/../me/123.jpg" }])
    .map(r => r.image_url), [place.image_url]);
});
test("nearby official landmarks take precedence and context is bounded", () => {
  const official = { ...place, user_id: null, latitude: 1.48,
    image_url: storage + "official/place.jpg" };
  const rows = select([place, official, { ...official, latitude: 1.50,
    image_url: storage + "official/other.jpg" }, ...[1,2,3].map(i =>
      ({ ...place, image_url: storage + "other/" + i + ".jpg" }))]);
  assert.equal(rows.length, 3);
  assert.equal(rows[0].official, true);
  assert.equal(rows[1].official, false);
});
