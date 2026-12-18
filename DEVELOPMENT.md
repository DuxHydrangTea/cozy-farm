# Cozy Hollow Farm: nhật ký phát triển

## Phạm vi

Bản Odin + raylib chạy trên Windows. Bản phát hành chạy không cần tệp đồ họa ngoài. Tài liệu gốc yêu cầu Farm, Shop Town, kinh tế khép kín, 4 cấp mở rộng, 4 mùa và JSON. Hướng dẫn chạy nằm trong README.md.

Mốc đầu tiên: build khung đã đạt. Các phần cây trồng/vật nuôi và lưu/tải đã qua kiểm thử riêng. Chưa coi là baseline hoàn tất cho đến khi cùng một bản build qua tự kiểm thử, kiểm tra lưu qua hai tiến trình, và ảnh Farm/Town ở 720p/1080p.

## Source layout and compatibility

- `main.odin` is the root launcher. `odin_test_forwarders.odin` keeps root
  Odin test discovery and names. Run the existing `odin build .`,
  `odin run .`, and `odin test .` commands from the project root.
- `src/cozy_farm/` contains the game implementation as one Odin package.
  Keep new Odin source inside this package instead of creating parallel
  implementation files at the root.
- The Python QA and packaging entry points remain in `tools/`. Geometry
  audit, workflow checkpoints and release provenance use the same sorted,
  repo-relative Odin names and exact bytes. Legacy flat source remains valid;
  a mixed layout or redirected source does not qualify.
  Use `python tools/check_odin_test_forwarders.py` to verify the named
  root test wrappers; the nested geometry-source gate runs the same check.
- The four immutable migration specimens remain at their exact
  `tools/fixtures/qa-migration-v[1-4].json` paths. Player progress, settings,
  profiles, screenshots and build outputs are not source and do not move.
  Keep new source/asset inclusion decisions explicit in the release audit. The root
  `.gitignore` covers local generated files without changing any historically
  tracked entry; fixture paths remain visible to Git and release validation.


## Optional local art

The optional player, town-character and scenery-tree sprites use **Kenmi's Cute Fantasy
Premium** art. Obtain your own copy from [Kenmi](https://kenmi-art.itch.io/cute-fantasy-rpg)
and follow the license included with it. Keep only your own local pack under
`assets/`, preserving its `Player/`, `NPCs (Premade)/` and `Trees/` subfolders. For
ordinary desktop play the game checks its working folder first, then the
executable's folder. No copying into source folders or compiling images into
the executable is needed.

Both character sets use 64×64 cells: the six frames in each idle row (south, east,
north), followed by the corresponding six-frame walk rows. West mirrors
east. Optional art does not change movement, collision or saves. The original
geometry remains the fallback wherever a required sheet is missing, invalid,
or cannot be loaded. Strawberries use the verified fourth growth row (y=96)
in local `assets/Crops/Crops_2.png`; the red-root row at y=128 does not match
Berry. Sunflowers use their own row. These are 16 x 32 plant frames.
Wheat and pumpkin use distinct growth rows in
`assets/Crops/Crops.png`. Melon intentionally keeps its geometric world art:
the red-fruit row in the local pack is a tomato, not a verified melon.
Leave these sheets separately optional, like the other art. Use `--qa-crop-assets`
with a Farm capture to verify the four private crop sprites and Melon's fallback;
the standard QA run keeps the geometry fallback for every crop.
Optional chickens use 32 x 32 idle/walking frames from
`assets/Animals/Chicken/Chicken_01.png`, on the same existing movement path
and using still art when motion is reduced. `--qa-chicken-assets` opts this
sprite into a private Farm capture. Optional ducks use standing, walking and
swimming rows from `assets/Animals/Duck/Duck_01.png`, on the original pond/shore
motion. Optional cows use the side walk/idle rows of
`assets/Animals/Cow/Cow_01.png` and keep the original barn shelter state.
Optional sheep use `assets/Animals/Sheep/Sheep_01.png`, with their own shorter
foot anchor and independent geometry fallback.
Owned bees use four 16 x 16 flight frames from
`assets/Animals/Bee/Bee_Flying_Animation.png` without changing their orbit or
night shelter. `--qa-livestock-assets` reports `QA_BEE_SPRITE` separately; a
missing bee sheet does not affect the other sprites or their readiness badges.
An empty trough in the cow or sheep pen indicates that an existing animal
can next be fed. It is not a watering station, source of feed or new target.
The optional local `assets/Outdoor decoration/Water_Troughs.png` uses only the
empty horizontal frame, and is omitted in high contrast, clean photos, or
when the sheet is missing. Check with `--test-farm-world-access --qa-livestock-assets`.
Animal Care may use a single optional local `assets/Outdoor decoration/Hay_Bales.png`
pictogram to identify the feed-stock line, not a new feed item. The accessible
text and bag counts are authoritative; inspect with `--qa-animal-care --qa-livestock-assets`.
The same capture optionally uses `assets/Outdoor decoration/Nests.png` to mark
ready chicken and duck eggs in the Ready column. The number and the separately
reported room for collection remain authoritative, including when the bag is full.
The farmhouse chest uses the open frame from its existing `Chest_Anim.png`
while its reachable storage panel is open. The anchor, bounds and target
are unchanged. Check the closed and open world frames and the panel with
`--qa-farm-chest --qa-farm-structures`.
The Workshop shows a small, static oven beside successful Bread and Berry Tart
receipts if `assets/Buildings/House_Decor/Furnace_Anim.png` is present. Refusals,
paired plans, non-bakes and high contrast retain standard text-only receipts.
Check the native examples with `--qa-artisan --qa-farm-structures`.
Use `--qa-livestock-assets` with a private Farm capture to compare load
and fallback; no pack art is ever shipped.
The farm and town use the full-tree frames of the oak,
birch, spruce and fruit-tree sheets, with the same ground contacts as the
original trees. For private visual checks, add `--qa-tree-assets` to
`--qa-panorama`, `--qa-town` or `--qa-snow`; by default, QA captures keep
the public fallback art.

Do not add the
download, its images (including modified copies), or generated sprites to Git,
source exports or release ZIPs. Only `assets/.gitignore` is tracked in that
folder. A source-only checkout and the portable release retain playable
geometry without requiring the pack.


### Review an optional object adapter

For an existing local building, furnishing, prop, icon, crop, livestock sprite
or tree, keep its exact repository module, named procedures and exact local PNG
paths in the separate source gate review. Never approve a general drawing API,
directory wildcard, dynamic asset discovery, or new terrain, road or fence work.
Previously shipped terrain exceptions stay frozen. Do not put art or generated
sprite fixtures in Git, builds, data exports, or release ZIPs.

After an explicit review, a local JSON review receipt documents one adapter.
Supply `category` (plural), `module` (repository-relative), `procedures` and
`sheets` (exact lists), `purpose` (one line describing the use and fallback), and
`fixtures` (the four labels `missing`, `corrupt`, `wrong_size`, `valid_anchor`).
Run `python tools/qa_object_art_review.py <local-receipt.json>` to compare it
against the already-reviewed source and check the tracked and staged inventories.
A receipt cannot register or approve a file or API. Its success is not evidence
that the synthetic cases ran.

Prove those four cases separately on a disposable working folder using only
generated synthetic PNGs: no pack, corrupt bytes, wrong dimensions, and correct
dimensions whose sprite anchors agree with the preexisting geometry. Keep the
normal source, asset-free compilation, PE payload, and existing ZIP checks even
when the art and fallback cases pass. Never copy a licensed pack into a test
fixture or share raw pack paths, images or hashes in a QA report.


To see what was actually exercised, run
`python tools/qa_object_art_coverage.py` (or use `--exe <candidate.exe>` to
scan and test an existing Windows candidate). The short JSON table distinguishes
geometry fallback from decoded synthetic sprites, and labels untested groups
rather than assuming they rendered. `--fallback-only` explicitly skips the
positive sprite and edge cases. The current matrix covers the four existing
trees, one chicken sheet and the plaza bench; the exact edge pair is a tree
canopy in the normal camera and a bench back using the Studio camera at
960×600 and 1280×720. It does not certify untested buildings, icons or crops,
any particular licensed pack, or release eligibility. The existing build
payload audit can still compare declared local sheets read-only, independently
of the generated art used to render these cases.

For the extended synthetic check, compile a candidate that includes the
crop identity correction (Melon stays geometric), then run
`python tools/qa_r5_object_coverage.py --exe <candidate.exe>`. It adds exact
scope lists for the farmhouse, workshop, chest, eleven reviewed item icons,
both plaza planters, and the four supported crop sprites across independent
sheets. Melon is an intentional fallback in all four stages. The F3 readout
describes loaded sheets on this machine; the synthetic report instead lists
what the fixtures actually painted. The report does not qualify the user's
licensed pack or unlisted assets. The separate legacy report still supports
`--fallback-only`.

## Terrain tile grid

Use 16 x 16 source pixels per terrain cell for the local Cute Fantasy
tilesheets. For example, Path_Middle.png and Water_Middle.png are single
cells; FarmLand_Tile.png is a 7 x 8 atlas. Bridges, cliffs, waterfalls, trees,
buildings, and animations can span multiple cells or have their own frames.
Do not slice them on the assumption that each asset is one terrain cell.

`src/cozy_farm/terrain_tile_grid.odin` converts compact atlas cells to source
rectangles and translates between terrain cells and world coordinates.
The shared Farm and Town configuration in `src/cozy_farm/terrain_map_grid.odin`
uses a 32-world-unit cell at origin (0, 0). The existing 1600 x 1000 maps
contain 50 columns and 32 rows, with only 8 world units (4 source pixels)
drawn from the final row. There is no stretching at the map edge.
Pixel-art tile textures should use point filtering. Camera zoom still
determines how many screen pixels those world units occupy.

The 36 crop slots still use the legacy save indices, but now derive their
paint and interaction centers from 2 x 2 terrain-cell footprints. The first
footprint begins at (352, 416), with center (384, 448); slots advance 64 units
along each axis. Keep old save positions, collision shapes, tree anchors and
navigation samples independent from these art cells.

Farm and Town can use the four local Grass_Middle variants and Path_Middle
from the Cute Fantasy pack. The grass replaces the flat base while retaining
decorations; the dirt paths texture their existing interiors on the same grid.
The original gradient and path art remain wherever a PNG is missing or invalid.
Unlocked farm plots also use four outer corners of the local dry farmland
sheet as a 2 x 2 patch. The crop, fertilizer/readiness markers and locked
plot art are unchanged; no wet-soil state has been added. Missing farmland
art preserves the existing geometric soil and crop rendering.
For private visual checks, add `--qa-terrain-assets` to a scene capture or
`--test-scenery-view`. QA uses fallback art unless the asset flag is explicit.

Farm structure sprites are also optional local art. The farmhouse, workshop,
storage chest, henhouse, dairy barn and apiary retain their original world
positions, interaction targets and collision. Missing or invalid PNGs and
High Contrast mode use the original shapes. To check the exact local sheets
in a screenshot or a culling test, add `--qa-farm-structures`; regular visual
QA uses fallback art otherwise. Do not distribute the local art pack.

## Vòng 01: danh sách 20 cải tiến

Các mục dưới đây là kế hoạch, không phải kết quả đã xác nhận.

1. Thao tác lô trên ô liền kề, không tiêu nửa chừng khi thiếu đồ.
2. Dự báo thời gian thu hoạch/sản phẩm theo thời gian còn sáng.
3. Túi hạt dự phòng chỉ khi rơi vào ngõ cụt kinh tế.
4. Chọn đúng thức ăn cho vật nuôi và hiển thị thức ăn sắp dùng.
5. Giữ bản lưu hợp lệ trước đó làm dự phòng.
6. Chặn ghi đè dữ liệu lưu hỏng hay đến từ phiên bản mới hơn.
7. Khôi phục dự phòng với xác nhận tường minh.
8. Chỉ dẫn nhập môn theo bước gần nhất.
9. Bản đồ chỉ vị trí người chơi và điểm đến dễ đọc hơn.
10. Nhật ký và thông báo nhiệm vụ rõ hạn, nguyên liệu và phần thưởng.
11. Báo giá cả lô trước khi mua/bán.
12. Đóng cửa hàng bằng chuột, trạng thái nút rõ.
13. Xem cách lấy nguyên liệu và cách dùng sản phẩm ngay ở quầy.
14. Tăng khả năng phân biệt Farm và Shop Town ngay trong khung hình.
15. Chỉnh độ tương phản, cỡ chữ và khoảng cách theo ảnh thật.
16. Làm nổi trạng thái sẵn sàng ở ô đất và chuồng mà không che biển.
17. Thêm ảnh các bảng cửa hàng, túi đồ và bản đồ ở hai độ phân giải.
18. Kiểm thử âm cho ảnh đen/lỗi dù mã thoát 0 và đo phân vị thời gian khung hình.
19. Chỉ tương tác bằng chuột khi bấm đúng đối tượng trong tầm.
20. Hiệu ứng hình học và nhãn nổi khi gieo, bón và thu hoạch.

Mỗi vòng: chọn 20 hạng mục, triển khai, chạy lại kiểm thử qua lối vào thật, ghi kết quả từng mục, sau đó chọn 20 hạng mục mới. Mốc chốt sớm nhất 22:00 giờ Việt Nam.


### Kết quả đã kiểm chứng, 20:28 giờ Việt Nam

Đã triển khai 20/20. Bộ kiểm thử Windows xác nhận 149 kiểm tra (86 gameplay, 6 lưu/tải hai tiến trình, 28 dự phòng/save lỗi, 20 xuất snapshot/khóa file, 9 input raylib); 10/10 ảnh đúng 1280×720 hoặc 1920×1080, không còn viền đen do khu vực cửa sổ. Cả hai lỗi mẫu (ảnh đen và log lỗi dù exit 0) đều bị phát hiện. Báo cáo: `qa-results/20261217T132857790988Z/report.json`.

Lượt mô phỏng không cấp tiền hoặc tài nguyên mở hết 4 cấp và bán Wool Cake. Gà đầu tiên ở vụ lúa thứ 6 nếu giữ tiền mua hạt; không tính đường đi hoặc thời gian mở menu, không phải lượt chơi tay có bấm giờ. Ca hiệu năng ngắn chạy không giới hạn FPS (không phải thời gian chơi dài); 286.63–413.47 FPS trung bình, p95 xấu nhất 5.217 ms trên máy hiện tại. Không dùng save thật.

## Vòng 02: danh sách dự kiến

Mỗi mục chỉ được đánh dấu sau khi kiểm thử thực tế; ưu tiên lại dựa trên lỗi phát hiện ở vòng 01.

1. Game chạy một kịch bản input bàn phím raylib qua vòng lặp chính.
2. Game chạy một kịch bản input chuột trên đúng ô và bãi trống.
3. Kiểm thử mở/đóng cửa hàng, chuyển cổng và bản đồ qua input thật.
4. Bộ test mô phỏng kinh tế đầy đủ lên cấp 4 qua cửa hàng, không cấp nâng cấp trực tiếp.
5. Kiểm thử số dư và nguyên vật liệu khi giao dịch thất bại.
6. Vùng va chạm nhà/quầy không khóa truy cập cổng, đất và NPC.
7. Trạng thái đứng/đi và hướng mặt người chơi phản hồi điều khiển.
8. Giao diện đầu game có trợ giúp mở lại mà không reset tiến trình.
9. Quy đổi cỡ chữ, nội dung và điểm bấm cho cửa sổ nhỏ hơn tiêu chuẩn.
10. Chụp cảnh đêm có luồng chuồng về và trạng thái cây tối.
11. Đo tải 36 ô, 20 vật nuôi với camera di chuyển qua biệt lập.
12. Mốc thời gian và ảnh từng ca trong báo cáo QA.
13. Hồ sơ xuất snapshot tùy chọn, không ghi đè save chính.
14. Chứng minh save chính vẫn nguyên vẹn khi thay file bị từ chối.
15. Xử lý khởi chạy khi thiếu save chính nhưng còn backup có thể phục hồi.
16. Chu kỳ giá hiển thị ngày hôm nay và xu hướng giá; không cần tra bảng mã.
17. Cách làm giàu từ giống trái mùa đáng giá mà không khóa giống nền.
18. Túi đồ ưu tiên số lượng, mục đang dùng và vật phẩm liên quan đến nhiệm vụ.
19. Hiển thị rõ công thức thiếu vật liệu nào ngay tại máy chế biến.
20. Bản đồ có mốc cổng, lối về và đích tương tác theo ngữ cảnh.


### Kết quả vòng 02, 20:38 giờ Việt Nam

Đã triển khai và kiểm chứng toàn bộ vòng 02. Bản ứng viên `qa-results/20261217T133724826683Z/report.json`: 247 khẳng định (179 gameplay, 14 replay input raylib, 6 lưu/tải qua hai tiến trình, 28 dự phòng, 20 xuất bản sao), 18 ảnh đúng kích cỡ, ca kiểm tra vẽ chỉ hình học và hai lỗi mẫu đạt. Có Farm đêm, camera di chuyển với 36 ô/20 con, và giao diện nhỏ 960×600; p95 xấu nhất 5.499 ms trong bộ đo ngắn không giới hạn FPS. Đã đọc ảnh thật để kiểm tra viền, nhãn và trạng thái đêm.

Bổ sung trong vòng: chăm nguyên chuồng có kiểm tra túi/thức ăn trước giao dịch; kiểm tra sản lượng cả 5 loài ở 30/60/144 Hz để sửa lỗi làm tròn khiến vật nuôi ăn hết nhưng không đẻ sản phẩm. Mục 17 ưu tiên gợi ý mùa/dự báo và lúa mì dự phòng, không cho phép gieo trái mùa trái với đặc tả.

Bản portable thử đã đóng gói tại `dist/Cozy-Hollow-Farm-Windows-x64-staged-20261217T133724826683Z.zip` (exe khớp bản QA và README; không chứa save, mã nguồn hay log). Chưa phải bản chốt.

## Vòng 03: checklist khả dụng và an toàn tiến trình

1. Lịch thời tiết tất định, không thêm dữ liệu vào save.
2. Hình học nhẹ cho mưa/tuyết và độ tương phản phù hợp.
3. Hiển thị thời tiết hiện tại và dự báo ngày hôm sau trong game.
4. Làm biển cổng/đường về dễ nhận diện từ xa.
5. Chế độ giảm chuyển động cho hiệu ứng, có thể bật trong game.
6. Bảng chẩn đoán FPS/thời gian khung theo nhu cầu, không che HUD chính.
7. Chơi `--demo` không đọc/ghi bản lưu thật.
8. `--help`/`--version` cho bản chạy độc lập và báo cáo có thể tái lập.
9. Kiểm thử đường đi qua mode demo kể cả F5/F6/F8/F9.
10. Chọn dòng/quầy bằng bàn phím, mua/bán bằng Enter.
11. Nhãn rõ đơn giá, số lượng lô và cách xác nhận.
12. Món thu mua đặc biệt luân phiên có giá công khai ngay tại quầy công thức.
13. Kiểm tra thu mua đặc biệt và ngưỡng số dư, không thay đổi nông sản gốc.
14. Phát hiện bản lưu bị cửa sổ khác sửa giữa hai lần autosave tuần tự.
15. Kiểm tra không ghi đè dữ liệu sau khi phát hiện xung đột.
16. Lượt chụp Farm toàn cảnh thấy đủ cổng và các chuồng.
17. Ảnh kiểm chứng trời mưa và mùa đông ở chế độ giảm chuyển động.
18. Không để HUD/click vào góc màn hình vô tình gieo hoặc mua nhầm.
19. Hướng dẫn ngủ, đổi ngày và ưu tiên việc cần làm khi đã tối.
20. Gói portable có mã SHA-256 và không đóng kèm tiến trình cá nhân.


### Kết quả vòng 03, 20:59 giờ Việt Nam

Đã kiểm chứng 20 mục bằng `qa-results/20261217T135655065402Z/report.json`: 312 khẳng định, 26 hình tự chụp cả ban đêm và độ phân giải nhỏ, kiểm thử nguồn vẽ hình học và hai bộ phát hiện lỗi mẫu. Có hai ảnh ban đêm riêng kiểm tra quầy và Field Guide; khu vực chữ trên nền kem giữ độ sáng như ban ngày. Lượt mô phỏng 300.000 bước cố định 60 Hz (~5.000 giây mô phỏng) chạy 36 ô và 20 vật nuôi xuyên ngày/mùa không GPU, không dùng tiến trình cá nhân.

`--demo` đã kiểm thử đọc/ghi, xuất và phục hồi đều bị vô hiệu; file giả không đổi từng byte. Khóa ghi theo dấu vết phát hiện **các lần ghi nối tiếp từ cửa sổ cũ**, không phải khóa giao dịch đồng thời giữa nhiều tiến trình. Bản chạy chính khớp SHA-256 `1ebf6e51fbe47432028c77c6c2c6d55289fc6a501db0e6c9d05948e201c49fd6`.

## Vòng 04: cây hiếm, giao diện và giữ tương thích

1. Snow Turnip mở cùng cấp 2, gieo mùa đông, có thu hoạch riêng.
2. Sunflower mở cùng cấp 3, gieo mùa hạ, có thu hoạch riêng.
3. Moon Plum mở cùng cấp 4, gieo mùa thu, có thu hoạch riêng.
4. Cửa hàng hiển thị đúng cấp/mùa, mua ngoài điều kiện không trừ tiền.
5. Hạt và nông sản hiếm có giá riêng nhưng không đổi giá/tuyến lúa mì đã đo.
6. Snow Turnip hỗ trợ mọi loài; hai loại còn lại có đúng nhóm vật nuôi tương thích.
7. Không âm thầm lấy nông sản hiếm khi vẫn còn thức ăn phổ thông.
8. Cây hiếm mỗi loại có hình, màu và giai đoạn dễ nhận ra.
9. Biểu tượng hạt/nông sản khi trang bị từ túi đồ.
10. Khóa gieo theo cấp, kể cả khi đã có hạt sẵn.
11. Đọc save V1 vào bộ nhớ, không viết lại khi chỉ mở.
12. Mục mới của save cũ mặc định trống, giữ nguyên cây/chuồng/ngày/công cụ cũ.
13. Khi lưu V2 có cây hiếm, giữ bản V1 trước đó nguyên byte trong .bak.
14. Mở được .bak V1 và thử đọc V2 mới trong tiến trình riêng.
15. Kiểm tra chặt shape/ordinal của V1, không chấp nhận gắn cây V2 vào save V1.
16. Cơ chế túi đồ hai trang khi có nhiều mục.
17. Chọn hạt/đồ ăn ít dùng từ túi mà không cần thêm phím số.
18. Field Guide chỉ mùa, cấp mở và cách chọn hạt hiếm.
19. Lượt chơi mô phỏng mua → trồng → thu → bán cả ba cây hiếm sau đủ bốn cấp.
20. QA hình ảnh cây hiếm và trang hiếm của túi, và thử đường đọc/lưu tương thích.

Vòng 04 được ghép và kiểm tra trong staging trước; trong khi đó .exe đang dùng vẫn là bản vòng 03 có QA xanh.


### Kết quả vòng 04, 21:06 giờ Việt Nam

20/20 đã triển khai. Bản QA staging `qa-results/round4-migration-fallback/qa-results/20261217T140353238331Z/report.json` đã qua 394 kiểm tra và 29 ảnh. Giống hiếm mở theo cấp 2/3/4, mỗi cây có mùa, hình học và khả năng dùng làm thức ăn; lượt thử tự động mua, trồng, thu và bán đủ ba cây sau khi tự mở bốn cấp. Túi hai trang và ghim hạt từ túi đã chạy trong game thật.

Bản V2 thử với đúng fixture V1 do QA cũ tạo. Chỉ tải V1 không hề ghi lại file; lưu V2 có cây hiếm tạo .bak khớp từng byte với V1 trước đó. Hai tiến trình riêng xác nhận dữ liệu thường và mới, và từ chối JSON V1 chứa ordinal/key chỉ có trong V2. Không mở save cá nhân. Đã ghép nguồn `93e051dd5cd1c3175c770c8d75b6a62f85cd47c5ceeab8f985eda9eb85708296`, file chạy `e04572e96f45236af47ceadffd500d61acd154c429fab7ed6cdda1746bf978c1` xác minh từ đúng bản QA.

## Vòng 05: vòng đời chạy thật, nhật ký và tránh thao tác nhầm

1. Qua đúng lối đóng cửa sổ chính khi chạy game mới, không giả lập bằng API save riêng.
2. Tiến trình mới đọc đúng vị trí, giờ và phím chọn đã dùng trước khi đóng.
3. Thoát bình thường khi có primary hỏng không thay đổi nội dung file.
4. Khi hai cửa sổ có tiến trình xung đột, giữ file mới và tách phiên cũ thành snapshot lúc thoát.
5. Không tạo snapshot thứ hai nếu người chơi đã tự xuất bằng F6.
6. Hiện nhãn Demo rõ ràng trong game.
7. Hiện nhãn bản lưu đang bảo vệ, có phím xử lý.
8. Nhật ký L hiện giao dịch, số tiền tăng/giảm.
9. Nhật ký cộng gộp chính xác vật phẩm thay đổi qua thao tác hàng loạt.
10. Nhật ký ghi mốc nghỉ, qua cổng và nâng cấp.
11. Lọc nhật ký nông trại/chợ/nhiệm vụ, cuộn được và không ghi thao tác không có hiệu lực.
12. Giữ đúng hàng bàn phím được chọn khi danh sách chợ thay đổi.
13. Nhấn Enter sau khi bán hết không vô tình bán hàng kế.
14. Hiện tổng giá và tồn kho dự kiến trước khi bán.
15. Chỉ đường mua gà theo giá thật trong ngày và tiền còn lại mua hạt.
16. Hướng dẫn không xem khẩu phần cuối cùng là hàng dư có thể bán.
17. Dấu trỏ phân biệt trong tầm/ngoài tầm bằng hình và chữ rõ ở 720p.
18. Dùng một phép hit-test cho click/dấu chỉ, không tương tác xuyên qua HUD.
19. Gói portable chạy được chỉ với exe và README, kiểm tra từ thư mục sạch.
20. QA và manifest bao phủ mở/thoát thật, snapshot xung đột, nhật ký trên cửa sổ nhỏ và báo cáo có mã băm.

Vòng 05 chạy thử trước trong `qa-results/round5-stage`, không sửa bản đang dùng tới khi có QA xanh.



### Kết quả vòng 05, 21:19 giờ Việt Nam

Đủ 20 mục. Báo cáo `qa-results/round5-stage/qa-results/20261217T141240841005Z/report.json`: 438 kiểm tra, 31 ảnh; qua hai lần chạy thật để xác minh đóng/mở game, một lần đóng với file hỏng nguyên byte và hai ca xung đột. Primary mới giữ 808 xu, snapshot riêng giữ 405 xu trong cả hai ca; F6 không tạo bản trùng. Nhật ký Daybook và con trỏ mới được kiểm tra ở kích thước sử dụng thật. Cập nhật file chạy chính đúng SHA `8ec2f27cc0c2f363cb48e9be1288ea0da53c7b2d71f4898421818e9cf4231fb8`. Không dùng save cá nhân.

## Vòng 06: tay cầm, camera và ảnh người chơi

1. Tự nhận tay cầm do Raylib nhận dạng, tối đa bốn chỉ số, chọn tay cầm khả dụng đầu tiên.
2. Cờ `--no-gamepad`, không ảnh hưởng phím/chuột.
3. Dead zone cần trái chống tự bò khi cần lệch nhẹ.
4. D-pad điều khiển đi bộ và chọn phần tử.
5. Chuẩn hóa di chuyển chéo tránh tăng tốc ngoài ý muốn.
6. Nút dưới (A/Cross) tương tác trong thế giới.
7. Nút phải (B/Circle) đóng panel mà không làm hành động phía sau.
8. Nút trên (Y/Triangle) mở túi.
9. Nút trái (X/Square) mở bản đồ.
10. Start mở Field Guide.
11. Back mở Farm Daybook.
12. Bumpers đổi công cụ và đổi trang túi khi mở.
13. Nhấn cần trái để chạy, nút cò phải dùng thao tác theo lô.
14. Nhấn cần phải hoặc Z đổi camera rộng trong giới hạn bản đồ.
15. Điều hướng và xác nhận tại chợ, giữ nút không mua lặp.
16. Chọn và trang bị vật phẩm từ túi bằng tay cầm.
17. Điều khiển bản đồ, nhiệm vụ và lọc Daybook.
18. Gợi ý nút tay cầm trong HUD; Help bằng chuột dùng vùng click chính xác.
19. F2 chụp đúng khung ảnh hiện tại ra thư mục screenshots, hỗ trợ OneDrive có ký tự tiếng Việt.
20. Cờ CLI sai dừng an toàn trước cửa sổ/save; replay tay cầm và ảnh F2 được đưa vào QA.

Tay cầm được chạy qua bộ phát lại trạng thái đầu vào, không tuyên bố đã thử một tay cầm vật lý. Vòng 06 staging tại `qa-results/round6-stage`.


### Kết quả vòng 06, 21:30 giờ Việt Nam

Đủ 20 mục. Báo cáo `qa-results/round6-stage/qa-results/20261217T142844007641Z/report.json`: 458 kiểm tra, 32 ảnh. Replay tay cầm qua chuyển động, lô đất, túi, bản đồ và mua hạt trong cửa hàng; không có tay cầm thật được thử. Trình QA phát hiện ảnh F2 đầu tiên hoàn toàn đen, đã sửa bằng cách kết thúc lô vẽ và chụp trước lúc đổi bộ đệm. Lượt kiểm thử cuối xác nhận file F2 đúng 1280×720, có nội dung, cả bốn mép đều hợp lệ và không tạo save. Cờ CLI không hiểu trả exit 2 trước cửa sổ/lưu.

Bản .exe công bố từ vòng này có SHA-256 `0b3131377235fa4cb5876921c32728e7cd2092cc7f8a425b7aba98f091882a5f`. Gói staging khớp ZIP SHA-256 `b17b9c8dfe58a05e984e5ee0892f4c54ea4c06e4d7445a7b0494d34358588b76`.

## Vòng 07: đóng ngày có chủ đích và đo tốc độ 60 FPS

1. Bảng xem lại trước ngủ khi có cây/sản phẩm chín hoặc việc đến hạn.
2. Đếm đúng nhiệm vụ đã nhận, hết hạn tối nay.
3. Đếm nhiệm vụ làm được mà không dùng trùng một lượng hàng.
4. Hiện rõ cây/sản phẩm đã sẵn sàng không biến mất khi ngủ.
5. Dự đoán mốc cây tiếp theo theo phân, công cụ và thời gian sáng.
6. Dự đoán mốc vật nuôi có thực ăn, không tính con chưa cho ăn.
7. Dự báo thời tiết/mùa ngày mai ngay trong bảng.
8. Không thêm bước xác nhận khi trang trại không có việc đang chờ.
9. Cho người chơi hủy bằng phím, tay cầm hoặc chuột mà không đổi ngày.
10. Xác nhận sang đúng một ngày và xử lý việc hết hạn trước khi lưu.
11. Kiểm thử ngủ/lưu thật trong một tiến trình, mở lại ngày/đồ/vị trí trong tiến trình khác.
12. Nhắc khi bắt đầu mùa mới và tiến trình đã được lưu.
13. Nhật ký L ghi mốc đổi mùa.
14. Ảnh F2 có tên theo ngày và khu vực, vẫn chống trùng.
15. Ước lượng mua gà và đủ tiền hạt theo khoảng cách/giá thật, không giả là chơi tay.
16. Replay tay cầm chuyển trang túi rồi trang bị hạt hiếm.
17. Replay cò phải + nút xác nhận gieo nguyên lô đúng ô.
18. Ca đo 240 khung 1080p có giới hạn 60 FPS và camera di chuyển qua 36 ô/20 vật nuôi.
19. Ảnh QA bảng ngủ ở kích cỡ chuẩn và nhỏ; qua kiểm tra viền/độ sáng.
20. Cổng nghiệm thu và gói portable kiểm tra cả ngủ, camera, F2 và checksum cùng một bản biên dịch.


### Kết quả vòng 07, 21:33 giờ Việt Nam

Đủ 20 mục. Báo cáo `qa-results/round7-stage/qa-results/20261217T143118966409Z/report.json`: 489 kiểm tra, 35 ảnh, đã xem hai bố cục bảng ngủ. Ca 1080p 36 ô/20 vật nuôi/camera đi qua nông trại với giới hạn 60 FPS: **59,93 FPS trung bình**, 16,668 ms trung vị, 17,218 ms p95 trong 240 khung. Lượt kiểm tra không giới hạn chạy riêng; không dùng con số cao hơn đó để diễn tả bản chơi giới hạn 60. Lần ngủ/lưu và lần mở lại ở hai tiến trình riêng hoàn toàn bỏ qua save cá nhân.

Ước lượng mua gà: 695 giây qua sáu vụ, gồm ước lượng đi bộ và chờ đến lúc ngủ; chưa tính thời gian thao tác menu hoặc chậm lại khi chơi tay. Giữ đủ tiền cho vụ hạt kế tiếp. Đã cập nhật .exe đúng SHA `b76af8ce9da7d3d6d74efe74639b0994fa58a2e2c37f6398faec06b09c198bee`.

## Vòng 08: Pause, hành động an toàn và kiểm tra gói phát hành

1. Esc tạm dừng khi đang ở ngoài bảng.
2. Nút Back/B của tay cầm có hành vi tương ứng.
3. Giữ nguyên thời gian trong game và vị trí khi tạm dừng.
4. Tập trung vào Resume ở mỗi lần mở, tránh chọn nhầm.
5. Mở Field Guide trực tiếp từ Pause.
6. Có thao tác lưu tay được đặt tên rõ trong Pause.
7. Không ghi đè save đang bị bảo vệ; giải thích lý do.
8. Demo hiển thị rõ thao tác lưu bị khóa.
9. Bật/tắt giảm chuyển động và thấy trạng thái trong bảng.
10. Chụp ảnh bằng mục menu mà không đụng tiến trình.
11. Quit đi qua cơ chế đóng game/lưu thật đã kiểm thử.
12. Ghi rõ quit ở Demo không tạo save.
13. Chuột, D-pad và xác nhận bàn phím không gửi hai hành động.
14. F11 chuyển cửa sổ không viền, không đổi độ phân giải Windows.
15. Kiểm tra bố cục Pause trên màn nhỏ.
16. Replay thời gian/di chuyển đóng băng rồi mở lại trong cả phím và tay cầm.
17. Replay xác nhận ngủ có xung đột lưu không đổi từng byte của bản mới.
18. Đo dài 600 khung ở chế độ giới hạn 60; ghi p95/p99 và khung chậm nhất.
19. Giải nén ZIP sạch với đúng exe/README rồi chạy bản thật không cần trình biên dịch.
20. Gói phát hành khớp mã băm, loại save/log cá nhân và hướng dẫn mọi phím mới.

Vòng 08 staging tại `qa-results/round8-stage`; chỉ chọn bản này sau QA đạt và không chốt trước 22:00.


### Kết quả vòng 08, 21:41 giờ Việt Nam

Đủ 20 mục. Báo cáo `qa-results/round8-stage/qa-results/20261217T143924816890Z/report.json`: 509 kiểm tra, 37 ảnh. Replay Pause 12 kiểm tra gồm Esc/B, đồng hồ đứng yên, nhấn F11 rồi trả lại chế độ cửa sổ, mở hướng dẫn, khóa lưu Demo và Quit. Ca xác nhận ngủ với file do cửa sổ khác vừa ghi để bản mới nguyên byte. Không đụng tiến trình cá nhân.

Ở 1080p với giới hạn 60, 36 ô, 20 vật nuôi và camera di chuyển, 600 khung chạy 59,87 FPS trung bình; trung vị 16,668 ms, p95 17,054 ms, p99 17,476 ms, khung chậm nhất 18,158 ms trên máy hiện tại. Đã giải nén gói riêng chỉ có exe/README, không dùng đường Odin trong PATH và chạy lại phiên bản, trợ giúp và kiểm tra logic. File chạy tại gốc dự án khớp SHA `887d8041e15d960da20c52b081c3b34ca165156d21a5437921ce52233598f6d0`.

## Vòng 09: replay đi lại nguyên ngày đầu, không dịch chuyển nhân vật

1. Bắt đầu từ vị trí, tiền và túi đồ thật của nông trại mới.
2. Chọn hạt từ luồng điều khiển thông thường.
3. Di chuyển liên tục từ cửa nhà đến ô trồng đầu, không gán vị trí.
4. Gieo ô đầu bằng tương tác và xác minh trừ đúng một hạt.
5. Đi đến từng ô còn lại và gieo đủ sáu hạt.
6. Chỉ tăng tốc phần chờ cây, không tăng tốc giao dịch hoặc dịch chuyển vị trí.
7. Đi lại đủ sáu ô chín và thu đúng sản lượng.
8. Đi qua nông trại tới cổng trông thấy.
9. Xác minh cổng bắt đầu hiệu ứng fade thật.
10. Xác minh sang đúng Shop Town sau fade.
11. Đi vòng thân quầy thay vì xuyên qua quầy.
12. Mở quầy thu mua khi đứng ngoài mặt trước.
13. Bán đúng lô năm, giữ lại một phần thức ăn.
14. Xác minh tiền vào khớp giá hôm đó.
15. Đóng quầy và đi qua làng sang cửa hàng hạt.
16. Dùng đúng tiền nhận được để mua lượng hạt mới, xác minh tồn kho.
17. Đi tới cổng về và mang đúng hạt/thức ăn về Farm.
18. Đi tới giường và ngủ sang ngày 2 qua luồng game thật.
19. Chụp quầy đang giao dịch và cảnh bình minh từ hai khung replay, kiểm tra 720p và tránh save cá nhân bằng Demo.
20. Chỉnh độ rõ của Pause và bổ sung toàn bộ replay vào cổng nghiệm thu của gói phát hành.

Vòng 09 là kiểm thử hành trình và chỉnh trình bày, không đổi định dạng save hay kinh tế đã cân bằng. Staging tại `qa-results/round9-stage`.


### Kết quả vòng 09, 21:44 giờ Việt Nam

Đủ 20 mục. Báo cáo `qa-results/round9-stage/qa-results/20261217T144223726430Z/report.json`: 541 kiểm tra và 39 ảnh, gồm 32 kiểm tra hành trình ngày đầu và hai ảnh đúng 1280×720 từ quầy thu mua và bình minh. Replay đi liên tục từ nhà tới ruộng, qua cổng, tới trước quầy, mua/bán và về giường. Chỉ rút ngắn thời gian chờ cây; không dịch chuyển nhân vật, không dùng save cá nhân. Bản 0.9.0 ứng viên: nguồn SHA-256 `5085169918a2430571e6d750851ce5d605587777b464f27c95452a8d939329b1`, exe `6b15a6aefa9ff89f332e6aeed9bda12e71b343fb338e2d32ab6c59717afb6935`.

Ca chính thức 600 khung 1080p, giới hạn 60, 36 ô, 20 vật nuôi và camera di chuyển: 59,87 FPS trung bình, trung vị 16,667 ms, p95 16,994 ms, p99 17,284 ms, tối đa 19,199 ms. Bản chính tại dự án vẫn là 0.8.0 cho đến lúc chốt sau 22:00; đang kiểm tra thêm gói portable độc lập.


### Kiểm tra gói trước mốc chốt, 21:47 giờ Việt Nam

Gói ứng viên `Cozy-Hollow-Farm-v0.9.0-Windows-x64.zip` đúng SHA-256 `2b590eca5af698225e83ed77ceef1964a9b159d9fcf3351d5e27497c155ab1de`. Xác minh trùng CRC/SHA của hai file thành viên; giải nén đúng exe và README và chạy độc lập với PATH hệ thống. Từ đúng exe trong ZIP, replay ngày đầu và ba ảnh bổ sung đều đạt, không tạo save.

Hai lần đo dài độc lập từ gói giải nén đạt 59,00 và 59,25 FPS trung bình, p95 17,074 và 16,977 ms. Có khung chậm riêng lẻ khoảng 136–154 ms; lượt đo bổ sung có ghi tách pha không tái hiện khung chậm trên 33 ms (59,87 FPS, p95 17,063 ms). Đây là đo trên máy hiện tại, không phải cam kết mọi khung đều đúng 60 FPS.


Kiểm tra bổ sung cuối buổi: bản chẩn đoán tách riêng chạy 3.000.000 bước mô phỏng 60 Hz (~50.000 giây trong game), qua hơn hai năm mùa và vẫn giữ hợp lệ 36 ô, 20 vật nuôi, kinh tế và trạng thái có thể lưu. Không đo GPU ở ca này, không dùng save cá nhân. Bản phát hành không thay đổi từ SHA đã kiểm chứng.

## Vòng 10: lập kế hoạch nông trại và chẩn đoán an toàn (qua đêm 17–18/12/2026)

1. Liệt kê trạng thái gieo thực tế của từng giống.
2. Hiển thị cấp mở của giống, không gợi ý gieo giống chưa mở.
3. Đếm số ngày đến mùa phù hợp tiếp theo.
4. Ước lượng ngày và giờ thu hoạch theo giờ sáng, công cụ và phân.
5. Phân biệt hạt cứu hộ và lúc đã có cách rời tình trạng thiếu hạt.
6. Nhận diện bình minh/trưa/chạng vạng/đêm bằng màu và ký hiệu.
7. Nhận diện nhà/cơ sở/chuồng theo dáng ở góc nhìn rộng.
8. Phân biệt vai trò các quầy bằng biểu tượng, không chỉ màu.
9. Gợi ý giữ lượng hàng dành cho món, nâng cấp và thức ăn.
10. So giá chợ với giá người mua món đặc biệt.
11. Biên nhận sau mua/bán, không thay giá hay tồn kho ngoài giao dịch.
12. Kế hoạch ngày ưu tiên việc thật sự làm được.
13. Cấp phát hàng chung cho các đơn sắp hết hạn, không đếm trùng.
14. Tóm tắt việc sáng hôm sau khi trời tối, có xét túi đầy.
15. Phân loại save chính và dự phòng ở chế độ chỉ đọc.
16. Hiện xung đột so với bản người chơi mở và đủ điều kiện phục hồi.
17. Kiểm thử fixture V1/V2/hỏng/mới hơn mà không đổi byte.
18. Bảng lịch gieo C, dùng chuột/phím/tay cầm và có dự báo theo dòng.
19. Bảng sức khỏe save F12 đọc theo yêu cầu; Demo không đọc gì.
20. QA qua đêm có khóa ca chạy, xác minh đúng source, tách headless/ảnh/đóng ZIP.

Staging: `qa-results/overnight-r10`. Bản đang chơi 0.9.0 và save không được dùng cho QA.


### Vòng 10 đạt (ứng viên 0.10.0)

Qua 596 kiểm tra, 47 PNG; ZIP đúng SHA 5e15d1d8502ac4f08f26cb8ce0d02608e5978ad68005d6cc8694ac057ed0281c. Báo cáo `qa-results/overnight-r10/qa-results/20261217T160643533797Z/report.json`; source SHA d86da92dab21a299914c63806dc731699b1e101c9a8f71db265e12e90a36ad1b. Headless, đồ họa và kiểm tra chạy từ bản ZIP đều đạt. 1080p 600 khung giới hạn 60 đạt 59,90 FPS trung bình; p95 16,996 ms. Lịch C, trạng thái chỉ đọc F12, kế hoạch và biên nhận được ghép; không đụng đúng file save hay chương trình đang chơi.



## Vòng 11: tuỳ chọn trợ năng và biến nông sản dư thành phân

1. Thêm công thức phủ luống từ lúa và dâu.
2. Thêm công thức ủ vườn từ dưa và bí.
3. Kiểm tra đầy đủ nguyên liệu và chỗ trống, không trừ dở.
4. Nhắc khi công thức dùng phần nguyên liệu cuối.
5. Chỉ mở compost ở gần xưởng nông trại.
6. Hiện trước nguyên liệu và sản lượng từng lô.
7. Bảng tuỳ chọn có bốn công tắc thời gian thực.
8. Chỉ ghi tuỳ chọn khi nhấn lưu.
9. Đọc file tuỳ chọn riêng mà không thay save.
10. Giữ nguyên tuỳ chọn sai định dạng hoặc của phiên bản mới.
11. Thử lưu tuỳ chọn, xung đột và Demo không dùng file người chơi.
12. Viền tiêu điểm tương phản cao, không chỉ dựa vào màu.
13. Phân biệt cây chín, đã bón và ô không tới được.
14. Tăng độ đọc biển mốc/thời tiết mà không đổi giao diện mặc định.
15. Lọc loại hàng ở chợ.
16. Giữ tiêu điểm hợp lệ sau lọc và báo số lượng lô có thể giao dịch.
17. Lộ trình các mốc mở rộng trong hướng dẫn.
18. Liệt kê chính xác thiếu gì để nâng cấp.
19. Chỉ đường tới nguồn nguyên liệu lúc phù hợp.
20. Replay và ảnh qua các bảng xưởng, tuỳ chọn, tương phản cao.


### Vòng 11 đạt (ứng viên 0.11.0)

653 kiểm tra, 53 ảnh. Headless, GUI và clean-room đều qua. Báo cáo `qa-results/overnight-r11/qa-results/20261217T160950995609Z/report.json`, source 27bb0cacc34148ee88fc8583305d17f61d4e2a9086cd92aff50845ebb814065e, ZIP SHA 91890e3bef909211eadd7c8299e02dd3c11a814e71f9d8d1dc98d21c6704808e. Ca 600 khung giới hạn 60: 59,91 FPS trung bình, p95 16,996 ms. Đã kiểm tra K ủ phân, F4 sở thích riêng, tương phản cao, lọc chợ và lộ trình nâng cấp; Demo không đụng save/tuỳ chọn.

## Vòng 12: ba món artisan và giữ tương thích save

1. Món Berry Tart ở cấp 1, dùng dâu và trứng.
2. Món Sunflower Crunch ở cấp 3, dùng hướng dương, trứng và lúa.
3. Món Moon Preserve ở cấp 4, dùng mận trăng và bí.
4. Đối chiếu giá món hơn bán nguyên liệu trong ngày trên đủ 28 ngày.
5. Giữ nguyên giá/rotating specials của quầy cũ.
6. Lọc món chế biến gồm cả ba món mới.
7. Giữ đúng khóa cấp và giao dịch nguyên tử của xưởng.
8. Biên nhận hiện số mẻ và lượng đồ mới.
9. Mô hình Pantry đọc đúng công thức đang dùng.
10. Hiện số mẻ thực hiện được theo nguyên liệu và chỗ còn trong túi.
11. Chỉ nguồn vật liệu thiếu: cây/vật nuôi/cửa hàng/quyền mở.
12. Phân biệt đã chín, đã cho ăn và mốc tiếp theo thay vì hứa đủ cả lô.
13. Panel J chỉ đọc, có thể xem từ hai khu vực.
14. Mỗi món có biểu tượng hình học khác nhau.
15. Guide/Roadmap chỉ xưởng khi thực sự có thể nấu và tránh lấy hàng giữ cho đơn.
16. Mở save V1/V2 mà không sửa byte hay dấu vết.
17. Lần ghi V3 có chủ đích giữ nguyên bản cũ trong .bak.
18. Không chấp nhận key món V3 giả gắn vào V1/V2.
19. Tiến trình riêng mở lại V3 và thấy đúng cả món mới lẫn vật phẩm cũ.
20. Ca kiểm thử cả hai thế hệ save và ảnh Pantry/Xưởng ở 720p và 960×600.


Result: QA 20261217T161255521365Z, 708 assertions and 57 PNGs. Source SHA 66325b9e34ba824809fa669bc13417146e89f725ab6a45b3c9160b2a9f5b6c48; EXE SHA 4c1ab8767a5531806b9112dc59a483155e7492c9039d9ddb636e629afa5192c7. Legacy open was verified without writes; explicit upgrade kept original backups byte-for-byte.

## Round 13 - Personal hotbar (0.13.0)
1. Assign active item using Shift plus slot.
2. Support triggers and controller A for assignment.
3. Keep slot 1 permanently Hands.
4. Allow duplicate placements deliberately.
5. Restore defaults from Preferences.
6. Support individual Backspace reset.
7. Show chosen item in each quick slot.
8. Report assignments in the action notice.
9. Show hotbar assignment context in Bag.
10. Expose keyboard controls in Options.
11. Expose controller controls in Options.
12. Show the active selected place in layouts.
13. Write assignments only through explicit options save.
14. Separate personal layout from gameplay save.
15. Upgrade options data to schema 2.
16. Read legacy schema 1 as default mapping.
17. Reject invalid option payloads safely.
18. Verify native keyboard/controller session transitions.
19. Capture hotbar layouts at standard/narrow widths.
20. Package and check an isolated Windows delivery.
Result: QA 20261217T161635754013Z, 762 assertions, 59 PNGs. Source SHA 1f12d8fca824d6cbce21b1579b6d40d9feda85a57d3ab1bc3bfde1bdb884a0d3; EXE SHA 6992dce9368bad9246e9f39ff411fff077852e62dcc87c9adf7321fe114792ce.

## Round 14 - Separate farm profiles (0.14.0)
1. Accept an optional lower-case profile slug at launch.
2. Retain the default progress location for main.
3. Limit slug length and character set.
4. Reject traversal spellings before window initialization.
5. Construct named primary files in a fixed profiles folder.
6. Derive named backup paths.
7. Scope reload and recovery to the selected profile.
8. Validate directory metadata before profile I/O.
9. Reject a Windows junction used as a progress folder.
10. Refuse source links before reading named progress.
11. Avoid creating progress folders on read.
12. Maintain no-progress Demo behavior.
13. Show scope badges in farm/world context.
14. Add F10 read-only progress overview.
15. Surface selected farm stats in the overview.
16. Add profile explanation to Field Guide.
17. Display local market quote trends in Q.
18. Prove independent Alpha/Beta progress and backups in separate processes.
19. Verify dashboard legibility at narrow/standard widths.
20. Run cumulative release suite and clean-room packaging.

Result: effective QA 20261217T162042265309Z, 843 assertions, 63 PNGs. An initial Windows optimizer access violation before graphics was retained; identical source rerun passed. Source SHA 58753762eaecdbedd574c3d067b0951efbd2ce40ebeda8a498c690c0f0b06024 and EXE 7e6f2716eda2f8c6bb7261386ae32f7df2d6ee1f43239f68c63ac011f2c65267.

## Round 15 - Vietnamese field guide (0.15.0)
1. Optional V guide without changing default language.
2. Vietnamese text with native single-character diacritics.
3. Coverage for uppercase and lowercase Vietnamese vowels.
4. Coverage for Đ and đ.
5. Independent deterministic text width measurement.
6. Đường nét anchored to native ASCII text baseline.
7. First-day tab with practical planting controls.
8. Contextual first-plot and season note.
9. Market and workshop tab.
10. Show real current quote context.
11. Explain what workshop does with eligible stock.
12. Save and profiles tab.
13. Reflect Demo no-progress behavior.
14. Reflect selected named profile.
15. Read-only guide with paused clock.
16. Keyboard traversal.
17. Controller UI traversal.
18. Mouse tab targets.
19. Verify all words are supported and fit with a native replay.
20. Capture all three pages at standard and narrow widths and package.

Result: QA 20261217T162443330203Z, 911 assertions, 69 PNGs. All three accented pages were readable and visibly distinct at both widths. Source SHA 95d44a484c3f93d76bf421418bc96cca498b64a508a050d8237354fd6ee7ea6f; EXE SHA 39c77e8b1e5dbdcb145051c048f1010fc35ae72e4d1437d963f436d442cb053d.

## Round 16 - Photo Studio (0.16.0)
1. O opens optional Studio from the free world.
2. Use independent camera without movement.
3. Freeze clock, farm simulation and live FX.
4. Pan with WASD or arrow keys.
5. Pan with pad stick or D-pad.
6. Normalize diagonal pan speed.
7. Zoom via wheel.
8. Zoom with controller shoulder triggers.
9. Clamp against world bounds.
10. Cycle four Farm subjects.
11. Cycle four Town subjects.
12. Preview four lighting styles without changing the farm clock.
13. Toggle off framing and controls with H.
14. Draw optional high-contrast framing.
15. Capture clean scenery without HUD, waypoint or hover marker.
16. Keep normal F2 naming unchanged.
17. Insert distinct Studio marker into exclusive PNG names.
18. Refuse linked screenshot directories.
19. Show readable local capture success/failure.
20. Verify native replay, folder refusal and clean/overlay pairs.


Result: QA 20261217T162825825752Z, 957 assertions, 74 PNGs. Native capture was clean and edge-lit, no gameplay save. Source SHA 063f55a317452f65f0e03f37a4b9d3e3968d68aac84fa3daa0bf5120c75675f3; EXE c272d045822300f6c5a6dc9b0c980a96ce73858fd49792cf3c91d4b602bf643f.

## Round 17 - Seasonal festivals (0.17.0)
1. Open optional U schedule from the world.
2. Add controller LB+RB access.
3. Define a recurring finale on each season's last day.
4. Open exactly at the morning boundary.
5. Close exactly at early evening.
6. Explain local festival hours.
7. Point to Town Fountain Plaza.
8. Show the next actual finale date.
9. Display before-open, open, closed and off-day statuses.
10. Add four distinct festival titles.
11. Add seasonal Mira and Theo stories.
12. Surface relevant real crop field notes.
13. Distinguish planting season from existing crop growth.
14. Quote normal real market sale prices and stock.
15. Never transact from the board.
16. Dress the plaza with native seasonal bunting.
17. Keep small lantern accents out of walking lanes.
18. Keep festival decorations collision-free and optional.
19. Preserve actual-world festival attendance under Studio lighting changes.
20. Verify the four-season schedule, read-only replay and capture set.


Result: QA 20261217T163154805825Z, 1009 assertions, 80 PNGs. Strict schedule, plaza and both seasonal examples passed without save/charge. Source SHA 41a67f087f0b0810b1f98d1be5351d823beb93afa64487ecea31e29eb54e56f1; EXE 99143c9fe6129e7da2b579c6eb98f56efa2954c8d65d41aa15bf136f7e8d683d.

## Round 18 - Courier orders (0.18.0)
1. Open the G order board from the free world.
2. Add LB+Y controller access.
3. Start daily requests from day 2.
4. Choose fixed ingredients from the date.
5. Keep early requests on familiar wheat.
6. Rotate seven existing seasonal harvests.
7. Explain farm-level gates without re-rolling the item.
8. Rotate six optional courier recipients.
9. Advertise actual bag availability.
10. Use fixed transparent payouts.
11. Limit delivery to the Town Market counter.
12. Review hand-in before confirming.
13. Reject insufficient goods without changes.
14. Reject overflowing the coin pouch.
15. Exchange exact goods and payout atomically.
16. Prevent multiple claims that day and across reload.
17. Draw distinguishable waiting and delivered envelope seals.
18. Upgrade save schema to bounded V4.
19. Read V1–V3 unchanged and keep old raw backup on explicit save.
20. Verify UI, state guards, migration and clean-room release.


Result: QA 20261217T163530676422Z, 1075 assertions, 86 PNGs. Historical file bytes were preserved by each V1 to V4 upgrade; original V3 backup remained exact. Source SHA 3b39695f0a9b91600f7503711dc861683f53c3b0a557c4e0437881477ef01180; EXE 09b70e0f0cfe0734fdb82a660d9ab0ca2d9bb8857f8be8e1de39806dd4d1840e.

## Round 19 - Optional walking line (0.19.0)
1. N toggles a route from the playable world.
2. Controller LB+X toggles without opening Map.
3. Follow the current map pin, not an unrequested target.
4. Route to the local gate for another area.
5. Refresh after crossing the gate.
6. Follow moving targets without refreshing every frame.
7. Keep path state in Session, separate from Game.
8. Clear stale lines on reload.
9. Remove line immediately when the pin clears.
10. Limit path search to a fixed occupancy grid.
11. Sample live collision geometry in small steps.
12. Allow escape by old characters inside legacy blockers.
13. Never route back into a blocker.
14. Use a bounded near approach for blocked targets.
15. Smooth visible segments without crossing collision.
16. Use interaction-side approaches for all five Town stalls.
17. Add an accessible dotted line and destination flag.
18. Suppress lines in Photo Studio and modal panels.
19. Verify route states and exact untouched V4 save bytes.
20. Replay routes through actual movement and verify release images.


Result: QA 20261217T163927344123Z, 1118 assertions, 92 PNGs. Real route contrast is local; same Farm camera changed only 193 pixels at 960. Source SHA 4e167105241465b301ed19ea26a58215241aa7acf9d88b5a01c2ea1eb0cae102; EXE 8077a516d0193f2b1b6851953fef69dae1545a83d3343c45b37c5b6b5bffe912.

## Round 20 - Farmhouse storage chest (0.20.0)
1. Add a real chest near the farmhouse without blocking the door.
2. Open by B within Farm range.
3. Open from controller LB+B within range.
4. Refuse remote or Town transfers.
5. List bag and chest counts side by side.
6. Sort stocked items consistently.
7. Filter all, supplies, crops, livestock, or artisan.
8. Expose a compact keyboard/controller and mouse UI.
9. Choose deposit or withdraw explicitly.
10. Preview quantity one.
11. Preview up to five.
12. Preview maximum exact transferable amount.
13. Never silently part-fill an invalid request.
14. Maintain separate 999-item stack caps.
15. Keep stored goods out of crafting, planting and market.
16. Render chest and matching high-contrast icon.
17. Persist chest contents in V5.
18. Keep V1–V4 open read-only until a clear save.
19. Verify exact V4 backup and distinct named chest contents.
20. Verify native transfer replay and separate preview panels.


Result: QA 20261217T164413150489Z, 1176 assertions, 98 PNGs. Native transfers and exact V4 backup, separate named chests, and V5 isolation passed. Source SHA 60427b6d5777755d60630fbc967d1be9ecbd62a5bcd203da49a7237b576835b9; EXE a2d10b58ae3560ef94674893a13bc1a9f7885af1b1663f6b876128cbc7e8b212.

## Round 21 - Focus Assist (0.21.0)
1. Open the optional nearby selector with Tab.
2. Add controller LB+A.
3. Preserve normal E and mouse actions outside selector.
4. Use actual Farm interaction radii.
5. Use actual Town stall and gate radii.
6. Include moving NPCs only within talk range.
7. Exclude locked/nonexistent plots.
8. Keep exact distance ordering.
9. Preserve tie order deterministically.
10. Cycle forward with Tab/right/RB.
11. Cycle backward with Shift+Tab/left/LB.
12. Show clear one-based plots and live crop names.
13. Match the signs and real local recipients.
14. Draw readable edge-clamped target focus.
15. Pause farm state while choosing.
16. Confirm only the exact selected target.
17. Ignore batch modifiers for precision confirmation.
18. Cancel without opening Pause or performing an action.
19. Verify runtime-only state and exact V5 bytes.
20. Capture and test first, next, cancelled states.


Result: QA 20261217T164731049808Z, 1234 assertions, 104 PNGs. Exact one selected plot when holding Shift, marker x shift at both desktop widths. Source SHA 718817f344f7bfdd23012f776cbec76fb62e792f9ad5e6771cccf2dfd0885039; EXE fd4c24c5f4e3d4fd488017a142d81b1beb86552df6d521f81c88399122d1b89e.

## Round 22 - Conservative view culling (0.22.0)
1. Derive world bounds from the actual camera.
2. Use camera target and offset correctly.
3. Honor current zoom.
4. Retain an inclusive two-pixel guard.
5. Reject non-finite view input safely.
6. Avoid clipping when camera is rotated.
7. Avoid clipping collapsed or implausible views.
8. Cull unseen lawn patches.
9. Cull unseen grass and flower tufts.
10. Cull unseen tree canopies and shadows.
11. Cull unseen shrubs and berries.
12. Cull only wholly unseen crop tiles.
13. Cull wholly unseen stall bodies and signs.
14. Cull merchant and NPC bodies conservatively.
15. Keep quest badges, readiness, map pins and action focus unaltered.
16. Cull air specks only when wholly outside.
17. Keep existing colors, draw order and input logic.
18. Compare exact Farm and Town render pairs.
19. Compare exact high-contrast night render pair.
20. Verify both widths and full release independently.


Result: original and reframe attempts preserved. With shared app-local pacer and richer Night fixture, final QA 20261217T171300123322Z passed 1285 assertions and 116 images; all three full/cull pairs at each width match exactly. 1080p: 240 frames 60.00 FPS / p95 17.781ms; 600 frames 59.94 FPS / p95 17.808ms, Win32 high-res backend. Source SHA 9b0d5f379dd6d6ae221dc9c7e534df1f5d3b0949d88d4bbaf3dcfe0586c7d115; EXE 7ec051186d94d03af0c47b25ebbcb2178523f15977dcb3a9bf705b1831500a2d.

## Round 23 - Animal care overview (0.23.0)
1. Add read-only animal care panel on Y.
2. Add controller RB+Y.
3. Inspect safely from either map.
4. Show all five enclosure rows.
5. Show actual housed count and capacity.
6. Show ready production separately.
7. Show hungry animals separately.
8. Show animals with paid work separately.
9. Show exact level locks.
10. Select species with arrows or mouse.
11. Show accurate enclosure location.
12. Show earliest pending daylight work.
13. Distinguish ready today from after dawn accurately.
14. Handle legacy near-ready precision.
15. Show relevant foods and quantities from the bag.
16. Do not imply chest stock participates in feed.
17. Show slots needed for product and fertilizer.
18. Use distinguishable status icons in high contrast.
19. Keep browsing leaves time, stock and exact save bytes unchanged.
20. Verify three exemplar scenes and native action replay.


Result: QA 20261217T171732655122Z, 1331 assertions, 122 images. Animal Care native replay6, six exact frames with no feeding/collection or save. Both native-pacer benchmarks around 60 FPS at p95 17.317ms. Source SHA 0658185d2a75f1d0e867ee23900fe3685b1c21d89a9cb4a08e6138801a64eb16; EXE 1f8096c2f07635f2681a3136c2698354a7b3af5e82505e045116f332d768fddf.

## Round 24 - Optional Vietnamese interface (0.24.0)
1. Keep English as the default.
2. Add Vietnamese choice in independent Preferences.
3. Use correctly accented built-in text.
4. Apply immediately before saving.
5. Retain a reversible English toggle.
6. Clearly label translation scope as partial.
7. Translate Preferences title and switches.
8. Translate status and save outcomes.
9. Translate Pause controls and statuses.
10. Translate top HUD area labels and coins.
11. Translate top HUD day, seasons, phase and weather.
12. Bound layouts at maximum supported values.
13. Translate planting calendar heading and date line.
14. Translate six shop headings.
15. Translate exact static trade hints.
16. Keep game rules, quotes and item data unchanged.
17. Add strict preferences V3 without changing game V5.
18. Read old options unchanged and default them to English.
19. Preserve custom hotbar and protect malformed preferences.
20. Verify previews, explicit options save and exact localized screenshots.


Result: QA 20261217T172148276423Z, 1375 assertions, 134 PNGs. Vietnamese options save only its independent V3 file; English preview did not rewrite the saved choice. Native frame cap around 60 FPS, p95 17.278/17.582ms. Source SHA 1ce7303e7e09b1d417d0938014d85b7b10527ba3ef8eec57baee440abb447a29f; EXE ef065fe63fc38308e08b8beeb204c6f9c25bfe558620d7e26e842ca510933059.

## Round 25 - Isolated practice farm (0.25.0)
1. Add optional --practice launch mode.
2. Never treat practice as a real farm profile.
3. Reject named profiles with practice.
4. Show a dedicated lesson picker.
5. Add native keyboard and controller selection.
6. Support mouse selection.
7. Show four distinct scenario illustrations.
8. Start a fresh isolated field lesson.
9. Let players plant with actual seeds and tools.
10. Let players harvest a real near-ripe crop.
11. Introduce the actual Town Market counter.
12. Trade a planted sample at normal prices.
13. Start a rest lesson at the real farmhouse after dusk.
14. Show genuine unfinished-work sleep review.
15. Allow practice feeding and collecting at a real pen.
16. Replay without carrying over dummy items or coins.
17. Preserve only runtime comfort settings during scenario reset.
18. Use existing Demo no-save guards, including manual actions.
19. Keep normal play unchanged if practice is not selected.
20. Verify the real lesson picker, transitions, safety, and captures.


Result: QA 20261217T172613384082Z, 1446 assertions, 142 PNGs. Practice native actions and safe isolated startup passed without real progress/preferences; exit guard rejects named profile. Source SHA df96ca539ae4336ab0a553716552eefaa9ce8425f35a8075d29b0de12fb311ab; EXE b566aa2a3650c5acc28cfb3c2718bfc38cf842b0c45f21a354aa1e3397e9a1fa.

## Round 26 - In-game controls reference (0.26.0)
1. Add F to open controls from normal play.
2. Add RB+B to open from the controller.
3. Keep the panel read-only.
4. Block actual save and export hotkeys inside the reference.
5. Block the actual restore and reload hotkeys inside the reference.
6. Keep time frozen while looking up controls.
7. Include an Explore category.
8. Include a Farm category.
9. Include a Town category.
10. Include a Save & options category.
11. Document verified keyboard and mouse shortcuts.
12. Document only verified controller shortcuts.
13. Explain real range and placement limitations.
14. Mark Market-specific controls accurately.
15. Explain Demo and Practice restrictions.
16. Provide direct left/right and Tab navigation.
17. Provide shoulder-controller navigation.
18. Provide clickable category targets.
19. Draw recognizable keyboard and controller chips.
20. Verify four screens and the no-action native replay.


Result: QA 20261217T173048085284Z, 1495 assertions, 150 PNGs. Save/export/reload/restore keys are blocked inside the read-only Controls reference. 1080p paced near 60, native backend. Source SHA 55cd285b22fc0ed45511ff9def2263409ba821995a2f41008aa2607c54dcd658; EXE 90dfed7c71f6bc5788eeaf45f32652826e88041114cf0022fd26d2d433252eb6.

## Round 27 - Safe simultaneous writes on Windows (0.27.0)
1. Use a native Windows session-scoped writer mutex.
2. Acquire without blocking a gameplay input.
3. Avoid persistent lock files.
4. Protect raw version/fingerprint check plus replacement.
5. Protect direct save writers.
6. Protect backup restoration.
7. Protect independent preferences writes.
8. Keep previews read-only and available.
9. Keep exported snapshots independent.
10. Distinguish Busy from protected or corrupt data.
11. Leave primary and token unchanged while Busy.
12. Keep morning Busy from locking the profile.
13. Give explicit manual retry instructions.
14. Give clear backup retry instructions.
15. Give preference retry instructions.
16. Keep primary safe when exiting during another write.
17. Attempt a separate unique exit snapshot when busy.
18. Keep Windows test lock namespace separate from actual game.
19. Verify two real peer processes and exact prior backups.
20. Preserve prior V5 and options V3 schemas.

## Round 28 - Cross-feature replay matrix (0.28.0)
1. Chest-to-hotbar sowing uses real stock.
2. Calendar rejects new out-of-season plantings without destroying crops.
3. Compost and animal ration survive dusk correctly.
4. Real market transactions make room for atomic harvest and repeat.
5. Courier delivery does not alter festival quote.
6. Market caps remain atomic with chest contents.
7. Artisan craft requirements and Prepared pricing agree.
8. Gate crossing retargets NPC without spending stock.
9. Read-only guide keeps active order and artisan reservations exact.
10. Live gate changes route while saved progress ignores pins.
11. Precision Focus and milestone route select their own distinct plots.
12. Demo rest preserves ripe crops and does not save.
13. Named in-memory V5 round-trip preserves real order and chest.
14. Malformed and unknown keys reject atomically.
15. Language, hotbar, focus and session do not leak into progress.
16. Demo interaction surfaces remain read-only.
17. Off-center culling retains visible plot/tree fringes.
18. Studio edge clamp keeps actual walking route unchanged.
19. Vietnamese long clock and Busy copy fit without graphics.
20. Compact high-contrast guide and controls fit with no state drift.

## Round 29 - Pause on window focus loss (0.29.0)
1. Pause normal play immediately when the window loses focus.
2. Keep the game paused after the window is brought forward.
3. Require a deliberate separate Resume gesture.
4. Consume the Resume frame before gameplay receives inputs.
5. Refuse Resume with movement controls still held.
6. Refuse Resume with batch modifiers still held.
7. Resume with Enter or numpad Enter.
8. Resume with controller A.
9. Resume with click on a focused window.
10. Keep crop and animal timers unchanged while away.
11. Keep time, resources, position and camera unchanged.
12. Invalidate old backup confirmations.
13. Invalidate old Courier confirmations.
14. Drop unprocessed photo capture.
15. Preserve original panel, profile, map pin and Guide.
16. Show clearly different away and ready text.
17. Fit the overlay in compact and localized layouts.
18. Provide per-launch opt-out and QA bypass.
19. Keep V5 progress and options V3 unchanged.
20. Verify exact branch behavior and away/ready/resumed captures.

## Round 30 - Unambiguous precision focus (0.30.0)
1. Suppress the competing ordinary nearest marker in Focus.
2. Hide the competing mouse-target marker in Focus.
3. Hide unrelated pin/stripe hints temporarily while choosing.
4. Preserve the existing pin and route state.
5. Keep the clean Studio rendering independent.
6. Preview the exact target's next action.
7. Distinguish selected seed planting from empty plot guidance.
8. Report genuine crop season or level gates.
9. Distinguish feeding and collecting at the selected pen.
10. Report complete but full-capacity collection.
11. Show the actual selected stall or NPC action.
12. Fit a separate action line on the focus card.
13. Make Previous clickable.
14. Make Next clickable.
15. Make Use clickable.
16. Make Close clickable.
17. Reject world clicks from bypassing selected action.
18. Cancel stale selections with no fallback.
19. Ensure single-action Shift behavior and exact V5 untouched during navigation.
20. Verify side-by-side clean focus markers and actual click replay.

## Round 31 - Controller chord regression matrix (0.31.0)
1. LB+B near the farmhouse opens the real chest, not Pause.
2. LB+B far away fails safely without storing goods.
3. LB+A opens Focus without immediately sowing.
4. Plain A still performs normal farming after Focus closes.
5. LB+Y opens Courier rather than Bag.
6. RB+Y opens Animal Care rather than Bag.
7. LB+RB opens festival without switching hotbar.
8. Plain Y still opens Bag.
9. LB+X toggles walking line without opening Map.
10. Plain X still opens Map and preserves walking-line state.
11. Start Guide and B close preserve accepted quest and pin.
12. RB+A Practice only resets enabled separate Demo.
13. RB+B opens Controls instead of Pause.
14. A in Save reference never saves or opens recovery.
15. B closes reference without falling through to Pause.
16. Plain B and A still pause and resume normally.
17. Studio RB cycles visual subject only.
18. Studio LB changes visual lighting only.
19. Studio B returns to the existing gameplay camera.
20. Disabled-controller mode ignores normal and chord input.

## Round 32 - Named farm picker (0.32.0)
1. Add opt-in --choose-farm before opening a game.
2. Keep direct default/CLI launches unchanged.
3. Do not combine picker with a preselected profile.
4. Do not combine picker with Demo or Practice.
5. Show Main separately without reading its content.
6. Read bounded named-profile filename metadata only.
7. Never create the profiles folder while browsing.
8. Reject linked/protected directories.
9. Reject linked entries and noncanonical filenames.
10. Ignore backups and snapshots.
11. Sort a bounded list of profile names.
12. Report when list may be incomplete.
13. Select listed farms with mouse or controller.
14. Type a profile with explicit separate focus.
15. Normalize ASCII uppercase.
16. Reject path punctuation and excess length.
17. Use distinct geometry for Main, named, new and protected.
18. Require explicit Play before opening a farm.
19. Support backing out without reading progress.
20. Verify metadata isolation, selection, input, and exact capture states.

## Round 33 - Read-only save comparison (0.33.0)
1. Add a compare page within F12 Save Health.
2. Open compare with Tab or RB.
3. Keep the existing health summary available.
4. Display the current unsaved session separately.
5. Display the verified primary file's stats separately.
6. Display the verified backup file's stats separately.
7. Project details from existing successful decode, not a second file read.
8. Omit details for malformed, missing, and unsupported files.
9. Show day and farm level.
10. Show real coins and bag item units.
11. Show planted plots and housed animals.
12. Show independent chest units and last delivered order day.
13. Use explicit placeholders when data is unavailable.
14. Make session-vs-primary numeric differences visible.
15. Make known raw-file conflicts clear.
16. Keep Demo from reading any progress.
17. Disarm a pending F8 on opening health.
18. Block save/export/recover/reload while reviewing.
19. Keep explicit backup recovery in its existing separate workflow.
20. Verify memory projections, UI safety, and three distinct captures.

## Round 34 - Paired Windows pace diagnostics (0.34.0)
1. Add opt-in local paired baseline/candidate diagnostic.
2. Require a previously green baseline report.
3. Require an actual validated candidate build record.
4. Confine accepted report paths to QA results.
5. Verify archived candidate and control executable hashes.
6. Record both compiled-source hashes.
7. Provide a non-graphics provenance-only mode.
8. Require explicit permission to launch benchmark windows.
9. Acquire the shared driver lease.
10. Acquire the shared engine/graphics lease.
11. Run A then B then A sequentially in separate fixture directories.
12. Use the same resolution, pan, plot count, and animal count.
13. Use the same 60 FPS cap and frame count.
14. Bound per-sample runtime and delay between samples.
15. Validate finite positive telemetry and ordered percentiles.
16. Retain screenshot integrity independently of animation variation.
17. Refuse unexpected files in each benchmark fixture.
18. Retain partial evidence if a probe fails.
19. Distinguish stable, candidate-only regression, and unstable controls.
20. Keep existing release floors and report results as diagnostic, not a gate override.

## Round 35 - App-local Windows frame pacing (0.35.0)
1. Use an unnamed Windows high-resolution waitable timer where supported.
2. Create no persistent timer object or configuration file.
3. Leave system-wide timer resolution and OS settings unchanged.
4. Use relative one-shot waits rather than periodic background callbacks.
5. Bound waits and cancel the timer on failure.
6. Fall back to the existing raylib cap if the backend is unavailable.
7. Switch off raylib's own cap only when the app timer is active.
8. Keep older timing support for non-Windows or failed timers.
9. Pace the real playable game through the same shared routine.
10. Pace the focus-paused draw path so it does not spin.
11. Pace the existing 240-frame load test through that same routine.
12. Pace the existing 600-frame load test through that same routine.
13. Keep uncapped stress and screenshot scenes uncapped.
14. Sample measured monotonic elapsed time after the wait.
15. Keep the same 36 plots, 20 animals, fixed simulation, and pan fixture.
16. Retain the same FPS and p95 release thresholds.
17. Keep the deadline phase through minor jitter.
18. Reset after long delays without a simulation catch-up jump.
19. Show the actual measured runtime and timer backend in F3.
20. Verify steady, jitter, overrun, suspended, and invalid clock behavior.

## Round 36 - Reproducible, safe Git release (0.36.0)
1. Keep the requested Git work attached to the verified big release.
2. Verify the expected main branch instead of assuming checkout state.
3. Verify the unique approved push destination.
4. Refuse to disturb an existing staged index.
5. Use an explicit canonical allowlist for intended release files.
6. Reject profile, screenshot, report and save path staging.
7. Keep the existing tracked save and exact committed blob.
8. Require the actual published source snapshot.
9. Require the exact packaged artifact checksum.
10. Include the already-tracked Windows executable only from the verified binary.
11. Keep a running Windows executable untouched if locked.
12. Check every intended index blob and file type.
13. Check every committed blob against the verified file.
14. Keep the previous commit parent and the user's history.
15. Refuse conflicts instead of force-pushing.
16. Push the exact verified commit ID once.
17. Verify branch inclusion before reporting success.
18. Reuse an already-created release commit after an ambiguous retry.
19. Keep the receipt free of save data and private paths.
20. Rehearse against a disposable local Git remote instead of real player data.

## Round 37 - Vietnamese quick-start and contextual controls (0.37.0)
1. Insert a short Vietnamese quick-start in the packaged README.
2. Explain the default starting balance and seeds.
3. Show the ordinary movement keys.
4. Show the actual wheat-seed quick key and Bag fallback.
5. Show manual sowing and harvesting without inventing watering.
6. Specify appropriate daylight growth for starter wheat.
7. Explain dusk and explicit sleep review.
8. Point to the calendar and farmhouse chest.
9. Explain the local Harvest Market purchase or sale controls.
10. Explain the real up-to-five batch limit.
11. Explain the optional Courier two-confirmation hand-in.
12. Clarify the festival board is read-only.
13. Document map pinning and optional walking line.
14. Document targeted Focus and its actual Use action.
15. Clarify practice mode never opens real progress.
16. Explain Photo Studio capture and local directory.
17. Explain optional high contrast, Vietnamese interface, and focus pause.
18. Explain profile, save, backup, Demo and Git boundaries.
19. Fix C to clear a pin on Map while preserving world Calendar.
20. Add native shortcut assertions for map, calendar and no progress writes.

## Round 38 - Native mouse input matrix (0.38.0)
1. Plant exactly one crop with an in-range click.
2. Refuse the same action out of reach.
3. Protect a plot visually covered by the hotbar.
4. Protect the reachable farmhouse while the chest is open.
5. Open the reachable Market without selling.
6. Verify a one-item Market sale uses the actual quote.
7. Require both separate Courier clicks.
8. Prevent remote Courier hand-in.
9. Pin and toggle an actual Map marker with the pointer.
10. Restore C clear-pin in the Map without opening Calendar.
11. Prevent blank Map clicks from reaching underlying plots.
12. Respect Guide child panel priority when clicking.
13. Toggle the language row by mouse without changing progress.
14. Keep explicit Save options blocked in Demo.
15. Prevent click-through from F12 Compare to field.
16. Select and close a profile preview without opening it.
17. Move Focus to the exact next target without acting.
18. Avoid capture from ordinary click in Studio.
19. Make Controls category selection read-only.
20. Make Animal Care row selection read-only.

## Round 39 - Seven-day Market Outlook (0.39.0)
1. Add a read-only outlook inside Harvest Market.
2. Show a discoverable clickable entry chip.
3. Open with Tab or RB while at Market.
4. Return directly to Market rather than triggering a trade.
5. Use the currently selected Market good when valid.
6. Default to a known real quote when no row is focused.
7. Show today and the six following dates.
8. Compute each actual scheduled Market quote.
9. Keep the earliest best date in a tie.
10. Show seasonal-bonus markers.
11. Give all seven prices a common visible scale.
12. Give best date a distinct shape and text.
13. Cycle real sellable goods with keys or controller.
14. Cycle goods with buttons inside the board.
15. Show actual bag stock without using chest contents.
16. Explain planting versus selling a held crop.
17. Distinguish normal quotes from Courier reward.
18. Freeze time and prevent stock, receipt, or save changes.
19. Restore exact Market focus and filter on return.
20. Verify actual seasonal quotes, controls, and read-only frames.

## Round 40 - Vietnamese text in five more panels (0.40.0)
1. Keep English default and old input behavior.
2. Use the existing explicit interface language preference.
3. Localize Animal Care title and read-only subtitle.
4. Localize Animal Care status column headings.
5. Localize locked and current-day animal timing notices.
6. Mark nonlocalized animal feed and collection details accurately.
7. Localize Chest title and item availability headings.
8. Localize filters and empty states.
9. Show direction and exact capacity-limited transfer in Vietnamese.
10. Keep non-saving Demo and F5 instructions clear.
11. Localize Controls category names.
12. Localize Controls headings and help while retaining key names.
13. Mark the scope of still-English binding rows.
14. Localize save comparison title and three sources.
15. Distinguish unavailable, unclaimed and valid numbers.
16. Explain compare and F8 recovery rules in Vietnamese.
17. Localize the seven-day Market Outlook header and help.
18. Keep Market quotes distinct from Courier payouts.
19. Use fitted accented day, season and best chart labels.
20. Verify displayed glyphs, widths, and five localized capture states.

## Round 41 - Lower idle draw rate (0.41.0)
1. Use a 30 FPS target only while away with automatic pause enabled.
2. Keep ordinary focused play at the original 60 target.
3. Restore active draw rate before accepting Resume.
4. Keep the simulation paused until a deliberate action.
5. Do not pass the Resume gesture into game actions.
6. Preserve the old pause opt-out behavior and normal cap.
7. Never use the idle cap in QA measured load tests.
8. Keep the timed stress fixtures unchanged.
9. Avoid changing pacer mode during repeated identical focus states.
10. Reset absolute deadlines only when the mode changes.
11. Reset last frame time when changing rate.
12. Avoid carrying a stale timer cursor into the next mode.
13. Reuse the same Windows timer rather than allocate per frame.
14. Respect 30 and 60 in the Raylib fallback too.
15. Keep disabled pacing inert.
16. Keep changes local to the app, not Windows settings.
17. Do not serialize any pacing state in progress or preferences.
18. Show actual target, not guaranteed speed, in the pause overlay.
19. Keep the compact, historic synthetic pause photos unchanged.
20. Verify focus, simulation, re-entry, options, and benchmark separation in pure tests.

## Round 42 - Vietnamese first-visit menus (0.42.0)
1. Preserve English as the default interface and display option.
2. Localize the Practice board header.
3. Localize all four lesson choices.
4. Explain the actual field setup with the near-ripe crop.
5. Explain Practice is independent of real saves.
6. Localize the Courier board header.
7. Localize the exact number of goods and reward.
8. Localize Market location and why remote delivery is unavailable.
9. Distinguish first review from deliberate second confirmation.
10. Keep optional orders distinct from story requests.
11. Localize festival status without changing its actual hours.
12. Show the exact current and next festival date.
13. Mark any English festival names/lore explicitly.
14. Localize Save Health primary/backup status.
15. Keep known external change and recovery instructions accurate.
16. Keep Demo from showing file data.
17. Offer a temporary F4 Vietnamese switch in profile picker.
18. Keep picker locale isolated from game preferences and saves.
19. Verify exact accents and layout with pure tests.
20. Verify five native Vietnamese menu captures using synthetic data.

## Round 43 - Pin a destination from its panel (0.43.0)
1. Add clear quick pins to Courier, Pantry, Calendar and Care.
2. Use P only in the supported panel context.
3. Make the same action clickable.
4. Keep the panel open after pinning.
5. Show a visible already-pinned state.
6. Use a pushpin and badge shape, not color alone.
7. Pin the actual Harvest Market counter from Courier.
8. Route from Farm through the relevant gate.
9. Pin the real Workshop from artisan Pantry.
10. Follow the selected Calendar crop.
11. Prefer the most advanced planted plot of that crop.
12. Fall back to Field if no matching crop is planted.
13. Pin the selected animal enclosure.
14. Pin the actual Apiary for Bee.
15. Do not take a delivery, trade, feed, plant or collect action.
16. Do not automatically enable walking line or move the player.
17. Refresh a stale runtime path after changing destinations.
18. Keep exact save bytes and the actual quest record untouched.
19. Document pin action and offer explicit click rather than hover.
20. Verify keyboard and pointer pin actions and distinct example captures.

## Round 44 - Review risky Chest deposits (0.44.0)
1. Evaluate the exact deposit amount, not the high-level quantity button.
2. Consider only a genuinely available bag stack.
3. Preserve ordinary one-action storage for safe transfers.
4. Leave withdrawal a one-action transfer.
5. Check actual jointly deliverable due-today NPC orders.
6. Count losses after a hypothetical removal rather than reserving everything.
7. Ignore already-short, expired or future NPC orders.
8. Check the actual selected item against a ready Courier request.
9. Ignore missing, full-pouch, claimed, or unrelated Courier offers.
10. Never transact to calculate impact.
11. Explain NPC/Courier impacts near the transfer button.
12. Provide the warning in English and Vietnamese.
13. Use a warning shape and separate pending-confirmation shape.
14. Arm the exact risky intent without moving anything on first press.
15. Require the same item, amount, date, bag count and risk when confirming.
16. Disarm when quantity, direction, filter, or selected stock changes.
17. Disarm when the chest closes or relaunches.
18. Allow the player to proceed explicitly without a mandatory reserve.
19. Keep the review out of V5 save data and transaction history.
20. Verify the warning, exact second transfer, and independent retrieval.

## Round 45 - Photo Studio weather preview (0.45.0)
1. Start every Studio visit with actual live weather.
2. Add Y to cycle only inside Studio.
3. Add controller X to cycle only inside Studio.
4. Include explicit clear preview.
5. Include explicit cloudy preview.
6. Include explicit rain preview.
7. Include explicit flurries preview.
8. Wrap safely back to live.
9. Use the existing game's real color palette and geometry.
10. Show a compact measured sky label.
11. Fit the control hint in the existing Studio footer.
12. Keep manual H clean preview behavior.
13. Keep PNG capture free of Studio chrome.
14. Keep season, daylight game clock and calendar unchanged.
15. Leave real crop and animal simulation frozen.
16. Leave market quotes and Courier offers unchanged.
17. Keep weather preview out of the V5 schema and options.
18. Update Photo Tips with exact input and scope.
19. Verify pure visual palette and wrapped-state boundaries.
20. Verify runtime controls and distinct clear/rain/snow captures.

## Round 46 - Bilingual Bag Finder (0.46.0)
1. Open Bag Finder from the Bag.
2. Keep normal bag selection and exit focus.
3. Provide screen-neutral shoulders and keyboard entry.
4. Accept bounded ASCII input plus supported accents.
5. Normalize Vietnamese accents for matching.
6. Match English and Vietnamese names regardless of display language.
7. Match meaningful multiword terms.
8. Sort with stable category priority.
9. Show only owned or eligible items.
10. Keep selected result visible.
11. Show result count.
12. Support arrow and controller navigation.
13. Support Escape and B without changing stock.
14. Provide a visible Clear control.
15. Handle a no-results query.
16. Handle an empty pouch.
17. Restore the previous bag slot on close.
18. Keep query and focus out of saves.
19. Verify bilingual pure and native controls.
20. Verify English/Vietnamese and empty screenshots.

## Round 47 - Large-text Field Guide (0.47.0)
1. Open a dedicated large-text page from V Field Guide.
2. Keep the ordinary guide as the default.
3. Use explicit Bigger text copy.
4. Support controller action and keyboard shortcut.
5. Share bilingual typography.
6. Measure line width using the production font.
7. Wrap on word boundaries.
8. Paginate using actual visible lines.
9. Keep manually selected page visible.
10. Handle empty text without a blank second page.
11. Keep punctuation attached during wrapping.
12. Provide previous/next actions.
13. Support mouse navigation.
14. Show current and total page.
15. Record only transient state.
16. Preserve the original guide on closing.
17. Default to page one for new entries.
18. Test a real two-page sample at production width.
19. Verify no save or clock changes.
20. Capture ordinary, large and page-two views.

## Round 48 - Daybook summary (0.48.0)
1. Open the in-session Daybook summary from its entries.
2. Add a bilingual chip for keyboard/controller and mouse.
3. Use Today as the first selected date.
4. Allow Yesterday only when there was a prior day.
5. Provide two independently labeled tabs.
6. Filter counts by recorded date rather than current view filter.
7. Count only still-retained events.
8. Remember whether older entries were overwritten.
9. Warn when the retained count is incomplete.
10. Show incoming and outgoing coins separately.
11. List recorded travel and progress counts.
12. Show bag additions, removals, and net.
13. Choose a notable logged item with a deterministic tie break.
14. Preserve signs and wide values.
15. Keep the underlying Daybook filter and scroll position.
16. Keep the panel read-only and pause progress while open.
17. Restore ordinary entries when dismissed.
18. Keep summary selection out of preferences and V5.
19. Test retained ring, day-one guard and forged save fields.
20. Verify native selection and today/yesterday/empty captures.

## Round 49 - Mouse dismissal in read-only panels (0.49.0)
1. Add the same unobtrusive mouse X to Controls.
2. Add it to Planting Calendar.
3. Add it to Animal Care.
4. Add it to the Vietnamese Guide in both text sizes.
5. Add it to Market Outlook.
6. Add it to the compact F12 Save Health view.
7. Add it to F12's expanded read-only comparison.
8. Return Market Outlook to the exact previous Market view, not the world.
9. Leave Guide topic and large-text selection as before when closing.
10. Clear only the transient F12 comparison flag when dismissing.
11. Keep farm map pins clickable and disjoint from the Calendar and Care X buttons.
12. Keep the Guide text-size toggle separate from its X.
13. Preserve the ordinary Orders and Pantry pin bounds.
14. Use the same painted box for the actual input hit target.
15. Require a deliberate inside click, not cursor motion, an outside click, or a release.
16. Maintain contrast in both palettes and both hover states.
17. Route an X click before ordinary modal actions to prevent double activation.
18. Keep save data, trades, inventory, and preferences out of the close path.
19. Verify odd viewport geometry, the minimum viewport and paired native input.
20. Capture independent mouse-close controls in five panels for graphical QA.

## Round 50 - Exact-output frame-local render reuse (0.50.0)
1. Keep a fresh pointer result local to each drawn frame.
2. Reuse exactly the same target, foot, and reach flag in the world and HUD.
3. Distinguish an observed miss from an absent pointer result.
4. Preserve clean Photo Studio and Focus Assist modes.
5. Preserve the ordinary HUD path when it is called independently.
6. Do not retain a pointer result across native event polling.
7. Produce animal positions in one ordered pass over the real slots.
8. Count previous same-species slots before any visibility cull.
9. Preserve the original offsets, trigonometry, and elapsed input.
10. Keep the commonly used animal interaction position function unchanged.
11. Reuse the shelter observation within a render pass.
12. Skip batching when no on-screen animals can use it.
13. Keep per-frame scratch off Session, progress, and preferences.
14. Check exact float parity over mixed herds, gaps, feeds, and dusk.
15. Check progress, cached state, and receipt invariants without file access.
16. Expose the legacy computation only through the isolated QA fixture.
17. Compare full decoded pixels between optimized and legacy, not file compression metadata.
18. Use native synthetic pointers at reachable plots, UI, Town, and high contrast.
19. Prove matching images for animal daylight and shelter cases.
20. Keep ordinary performance floors, builds, and packaged gameplay verification unchanged.

### Combined fixture replay

On Windows, after building a QA executable, run:

```text
python tools/qa.py --focused end-to-end --focused-graphics --exe <test-executable>
```

This diagnostic covers nighttime Map → Market/Courier → Seeds → bed and a fresh
dawn forecast; named recovery followed by a separate-process reopen; a 960×600
Studio borderless roundtrip, clean export and bilingual receipt; plus localized
launch overrides and throwaway-ZIP help checks. Profiles, progress and options
are generated in new QA case directories. The reports distinguish actual native
window geometry changes from synthetic focus events. This does not count as
physical playtesting or release eligibility and does not stage a release.

### Reviewed input and deferred capture

Trade accepts a changed batch size only after its offer is painted; hold Shift/RT, then confirm. A quest slot change, active-farm selection movement, or a parcel that ripens on the click frame cannot silently confirm the newly selected action. Manual Save and Export consume the action frame so the written revision matches the resources on screen. Desktop Resume and the transient HUD notice use presented geometry, not a newly resized or expired overlay.

Studio still defers a fresh F2 through the F11 viewport change, but a later explicit change to the lens, anchor, light, weather, or mode drops the old request. A pan that clamps to the same position does not discard the restored borderless bookmark. End-to-end evidence now marks real post-action states, including Farm morning on day three; this remains a generated-fixture diagnostic, not release or hands-on certification.

### Combined save, planning and animal workflow checks

Build a fixture executable with Save Feedback, Field Prep, delivery co-fit, Farm
Chores and safe Rehoming in the same source, then run
`python tools/qa.py --focused combined-workflows --focused-graphics --exe <test-executable>`.
Keep the active game closed or use a dedicated test desktop. The cases create
their own named synthetic profiles, verify an independent re-open, and report
which focus events were simulated. This diagnostic needs the listed features in the build; passing is not a
release gate or a hands-on playtest.

Check the strict current bilingual launch contract alone with
`python tools/qa.py --focused localized-launch --exe <test-executable>`. It
works without graphics or a staged release and uses a throwaway two-file bundle
in the QA workspace. Historical package verification remains unchanged.

### Drawable startup, safe quit and artifact budgets

Normal Play and the profile picker require a usable framebuffer before touching farm data. A frame with no drawable viewport polls events without consuming gameplay commands, changing the last good camera, or carrying an old capture or confirmation into the next drawable frame. The pointer gate tracks the viewport actually painted, not the size before F11. Entering borderless requires a 960x600 logical display area; leaving it is always possible.

Save & Quit completes one guarded save before closing. If it fails, stay in Pause and offer a retry or a separate double-confirmed Quit Without Saving. Ordinary OS close retains its guarded workflow. New photos, protected snapshots and corrupt archives publish complete synced files using same-directory non-replacement; primary and backup writers are unchanged.

PNG QA bounds encoded bytes before reading or decoding; ZIP clean-room extraction checks limits and hashes while streaming. Run cozy_farm.exe --probe-native-dpi --width=960 --height=600 only in a coordinated graphics environment. It does not change display settings or open farm data. Same logical and physical dimensions report unavailable, not a verified or release-eligible fractional-DPI result.
