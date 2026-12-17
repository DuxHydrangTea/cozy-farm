# Cozy Hollow Farm

Game nông trại 2D nhìn từ trên xuống, viết bằng Odin và `vendor:raylib`. Tất cả cảnh vật và giao diện được vẽ bằng hình học và chữ; không cần tải sprite, shader hay phông chữ ngoài.

## Chơi trên Windows

**Đã có bản ZIP:** giải nén, mở thư mục vừa giải nén và chạy `cozy_farm.exe`. Không cần cài Odin để mở bản `.exe`. Các bước sau chỉ cần khi muốn chạy từ mã nguồn.

1. Nếu chưa có Odin, tải từ [hướng dẫn chính thức của Odin](https://odin-lang.org/docs/install/). Trên Windows, cài Visual Studio Build Tools với **Desktop development with C++**, gồm MSVC và Windows SDK. Thêm thư mục Odin vào `PATH`, rồi mở PowerShell mới và chạy `odin version`. Bản phân phối Odin có sẵn `vendor:raylib`, không cần cài thêm Raylib.
2. Mở PowerShell ngay trong thư mục `cozy-farm`.
3. Chạy:

~~~powershell
odin run .
~~~

Biên dịch một file `.exe` để chạy lại mà không cần biên dịch:

~~~powershell
odin build . -o:speed -out:cozy_farm.exe
.\cozy_farm.exe
~~~

Chọn cửa sổ 1920×1080: `.\cozy_farm.exe --width=1920 --height=1080`. Kích thước nhỏ nhất là 960×600; dùng `--help` để xem tham số, `--version` để xem phiên bản. Dùng `--demo` để thử mà không đọc hoặc ghi tiến trình; `--reduced-motion` giảm chuyển động trang trí ngay từ lúc mở.

| Phím | Tác dụng |
| --- | --- |
| WASD hoặc phím mũi tên | Di chuyển |
| Shift | Chạy nhanh; giữ cùng **E** để thao tác theo nhóm ở ruộng hay chuồng |
| E hoặc chuột trái | Tương tác với đối tượng ở gần; dùng chuột để chọn dòng trong cửa hàng |
| 1–9 hoặc cuộn chuột | Chọn mục trên thanh công cụ |
| I | Túi đồ; dùng mũi tên hoặc chuột chọn vật phẩm, **Enter** trang bị |
| M | Bản đồ và nhiệm vụ. Chọn một địa điểm để ghim đường đi |
| L | Nhật ký nông trại trong phiên hiện tại |
| F1 | Cẩm nang và dự báo |
| Z | Đổi góc nhìn rộng / thường |
| F2 | Chụp khung hình game, lưu PNG vào thư mục screenshots |
| F3 | Bật/tắt chỉ số hiệu năng |
| F7 | Bật/tắt giảm chuyển động |
| Esc / B | Đóng bảng đang mở hoặc bật/tắt menu tạm dừng ngoài thế giới |
| F11 | Bật/tắt chế độ cửa sổ không viền |
| F5 / F9 | Lưu / tải lại |
| F6 | Xuất một bản sao tiến trình; không thay save chính |
| F8 | Xem bản dự phòng; bấm lại theo nhắc trên màn hình để khôi phục |

Thanh công cụ mặc định: **1** tay không, **2** hạt lúa mì, **3** hạt dâu, **4** hạt dưa, **5** hạt bí, **6** phân bón, **7** lúa mì, **8** dâu, **9** dưa. Chọn nông sản để cho ăn theo ý mình; nếu không chọn, game dùng thức ăn phù hợp trong túi hoặc lúa mì. **Shift + chuột trái** ở một số hàng cửa tiệm để mua/bán theo nhóm; số lượng hiện trên dòng giao dịch.

## Vòng chơi

- **Bắt đầu ở Farm.** Chọn **2**, tiến sát từng ô đất và bấm **E** để gieo. Lúa mì đầu tiên chín sau khoảng 84 giây ban ngày nếu chưa bón phân. Bấm **E** trên cây chín để thu hoạch.
- **Qua cổng sang Shop Town.** Mua hạt theo mùa ở quầy Seeds. Bán một phần nông sản ở Market để có tiền mua gà ở Animals, rồi giữ lại một phần nuôi gà. Để giao hàng kiếm thêm tiền, nói chuyện với NPC đi dạo và xem thời hạn ở bảng **M**.
- **Quay về vòng kinh tế.** Đến chuồng, tương tác để cho ăn hoặc lấy sản phẩm đã sẵn sàng. Mỗi lần thu còn nhận phân bón; dùng **6** để bón cho cây đang lớn. Đem cây và sản phẩm chăn nuôi tới xưởng để làm bánh mì, phô mai hoặc bánh len, rồi quay lại chợ bán. Quầy Tools dùng tiền **và** nguyên liệu để mở thêm đất, chuồng và giống.
- **Qua đêm, mùa và thời tiết.** Một ngày dài 10 phút thực; trời tối từ phút thứ 8 nếu chưa ngủ. Cây và tiến độ sản xuất tạm dừng trong đêm; vật nuôi về chuồng. Đến giường sau khi trời tối để sang ngày mới. Mỗi mùa dài 7 ngày; dâu gieo mùa xuân, dưa mùa hạ, bí mùa thu. Lúa mì gieo được quanh năm để luôn có đường quay lại vòng kinh tế, kể cả mùa đông. Dự báo hôm nay và ngày mai nằm trong bản đồ/cẩm nang; mưa và tuyết chỉ đổi hình ảnh, không thay tốc độ lớn hay giá.

| Nguyên liệu | Dùng ở đâu |
| --- | --- |
| Lúa mì, dâu, dưa, bí | Chợ, thức ăn, một số nhiệm vụ và công thức |
| Trứng, trứng vịt, sữa, len, mật ong | Chợ, đơn giao hàng, chế biến và nâng cấp tùy nguyên liệu |
| Phân bón | Tăng tốc cây đang lớn; có từ chuồng và tổ ong |
| Bánh mì, phô mai, bánh len | Bán hoặc giao cho NPC theo yêu cầu |

Có **6 ô đất ban đầu**, mở rộng qua **4 cấp** đến **36 ô đất**; tổng sức chứa tối đa **20 vật nuôi**. Tỷ lệ bón phân và thời gian lớn nằm cạnh bảng cây trồng; `PRICE_SCALE` trong `config.odin` là hệ số giá chung.

Một đường đi tham khảo: hạt lúa mì giá 5 xu và lúa mì ngày đầu bán 11 xu ở hệ số mặc định. Gieo đủ sáu ô; mỗi vụ tiếp theo dùng 30 xu mua lại giống và lời khoảng 36 xu nếu giá không đổi. Sáu vụ đủ để mua gà 240 xu và giữ ít nhất một lúa mì làm thức ăn. Riêng thời gian cây lớn cộng khoảng 8 phút 24 giây ban ngày; còn có đường đi, gieo, thu hoạch và qua đêm. Dâu mùa xuân hoặc giao hàng có thể giúp mua gà sớm hơn. Giá chợ dao động theo ngày và mùa.

| Cấp nâng | Mở thêm | Giá mặc định | Nguyên liệu |
| --- | --- | --- | --- |
| 1 | 12 ô, ao vịt, hạt bí theo mùa | 180 xu | 4 lúa mì, 2 trứng gà |
| 2 | 20 ô, chuồng bò, phô mai | 325 xu | 2 bánh mì, 2 trứng vịt, 2 phân bón |
| 3 | 28 ô, chuồng cừu | 520 xu | 2 phô mai, 2 sữa, 4 phân bón |
| 4 | 36 ô, tổ ong, bánh len | 790 xu | 3 phô mai, 3 len, 3 bánh mì |

## Lưu tiến trình

Game dùng `cozy-save.json` trong thư mục làm việc hiện tại. Game tự lưu khi ngủ và thoát bình thường; nhấn **F5** để lưu ngay, **F9** để tải lại. Khi chơi từ PowerShell nên mở đúng thư mục mỗi lần để thấy cùng một file save.

Nếu save chính bị hỏng hoặc đến từ phiên bản mới hơn, game không ghi đè lên nó. **F8** kiểm tra bản dự phòng; chỉ khôi phục khi bấm lại theo nhắc trong game. Dùng **F6** để xuất một bản sao độc lập mà không thay save chính hay dự phòng. Nếu hai cửa sổ lưu lần lượt, phiên đang giữ tiến trình cũ không ghi đè bản mới hơn. Có thể dùng **F6** giữ bản riêng rồi **F9** để tải bản mới nhất. Nếu thoát khỏi phiên bị xung đột mà chưa dùng F6, game thử tạo đúng một bản sao riêng, không đụng bản chính. Nếu đã dùng F6, lúc thoát không tạo thêm bản trùng.

## Kiểm thử tự động

Cần **Python 3.10+**; không cần cài gói Python. Chạy từ thư mục game:

~~~powershell
python tools/qa.py
~~~

- Biên dịch mới, kiểm tra mã vẽ dùng các hàm hình học cho phép, chạy test gameplay và kiểm tra lưu/đọc bằng **hai tiến trình khác nhau**. Các ca dự phòng, khôi phục và xuất bản sao có thư mục lưu riêng.
- Chạy Farm, Town, cửa hàng, túi đồ và bản đồ ở **1280×720** lẫn **1920×1080**. Kiểm tra kích thước, dữ liệu PNG, độ tương phản, màu sắc, ảnh tối/trống, ảnh trùng, viền đen do màn hình/DPI và tín hiệu có bảng giao diện ở giữa. Chạy thêm Farm ban đêm, cảnh camera di chuyển ở 1080p với 36 ô đất và 20 vật nuôi, kiểm tra bố cục cửa sổ 960×600 và ca phát lại input thật.
- Tự kiểm chứng ngược: màn đen và tiến trình ghi **ERROR** dù thoát với mã **0** đều phải bị từ chối.
- Mỗi ca chạy trong thư mục riêng dưới `qa-results/`, có thời gian chờ tối đa và lưu log. Bộ QA báo thất bại cả khi Raylib ghi lỗi nhưng trả mã thoát 0. Không dùng file save thật của người chơi.
- Kết quả xem trong `qa-results/<mã-lượt>/report.json`. Báo cáo tách FPS trung bình, thời gian khung hình trung vị và p95. Chúng được đo trong lần chạy ngắn, không tự chứng minh 60 FPS duy trì trên mọi máy. Hãy mở ảnh kiểm tra căn lề, văn bản và khả năng đọc; tự động kiểm tra ảnh trống không thay cho đánh giá bố cục.

~~~powershell
python tools/qa.py --self-test       # tự thử bộ đọc ảnh và nhận diện lỗi
python tools/qa.py --skip-visual     # bỏ các ca cần cửa sổ / ảnh
python tools/qa.py --extended        # thêm demo, mô phỏng dài, toàn cảnh, mưa, tuyết và UI ban đêm
python tools/qa.py --min-fps 60 --max-p95-ms 16.67  # tùy chọn ngưỡng hiệu năng
python tools/qa.py --exe .\cozy_farm.exe  # kiểm tra một bản đã biên dịch
~~~

Cần ZIP để chạy thử trên Windows x64? Dùng báo cáo QA xanh vừa tạo:

~~~powershell
python tools/package.py "qa-results/MA-LUOT/report.json" --manifest
~~~

Bản đóng gói thử trong `dist/` chứa đúng file chạy từ lượt test và README; không mang theo save, ảnh, log hay thư mục kết quả QA. `--manifest` tạo thêm một file kiểm tra SHA-256 bên ngoài ZIP; `--require-extended` chỉ đóng gói báo cáo đã qua bộ thử mở rộng.

## Cấu trúc và hướng mở rộng

- `main.odin`, `world.odin`: cửa sổ, input, camera, cổng và chọn đối tượng.
- `config.odin`, `data.odin`, `state.odin`, `weather.odin`: quy tắc, bảng tên, tiến trình trong bộ nhớ và dự báo.
- `farm.odin`, `animals.odin`, `shop.odin`: cây, vật nuôi, cửa hàng, chế biến và nâng cấp.
- `npc.odin`, `render.odin`, `save.odin`: dân làng, hình ảnh và lưu JSON.
- `tools/qa.py`, `tools/package.py`: chạy kiểm thử từ tiến trình bên ngoài và đóng gói đúng file chạy đã qua QA.

Hướng mở rộng sau khi vòng chơi ổn định: thời tiết ảnh hưởng mùa vụ, đơn hàng theo tuần, ghim tuyến đi trên bản đồ, nhiều hồ sơ lưu và tùy chỉnh kích cỡ giao diện.


## Giống hiếm và save phiên bản cũ

Snow turnip mở ở cấp 2 (mùa đông), Sunflower ở cấp 3 (mùa hạ), Moon plum ở cấp 4 (mùa thu). Chọn hạt trong túi và nhấn **Enter** để ghim lên thanh đồ khi không có phím tắt cố định. Từng loại bán được theo giá chợ và có mùa cao điểm riêng.

Game đọc save V1 cũ mà không sửa file lúc tải. Sau lần lưu bằng bản mới, tiến trình chuyển sang V2 và giữ bản V1 trong file .bak. Tệp thử V1 tổng hợp dưới tools/fixtures không phải save thật. Chạy python tools/qa.py --round4 để kiểm cả hai tiến trình di chuyển save, ba khung hình giống hiếm và bộ QA mở rộng. Khi muốn đóng gói bản đã đạt đủ, thêm --require-r4 vào tools/package.py.

## Nhật ký và kiểm tra lần thoát

Nhấn **L** để xem các giao dịch, thay đổi túi đồ, lần qua cổng, ngủ và nâng cấp trong phiên đang chơi. Nhật ký là bộ nhớ của phiên, không lưu vào file tiến trình.

Chạy python tools/qa.py --round5 để chạy qua cửa sổ game thật, đóng và mở lại save bằng tiến trình thứ hai, thử thoát khi save hỏng và kiểm bản sao xung đột. Bộ này còn chụp Daybook ở 720p và cửa sổ 960×600. Thêm --require-r5 khi đóng gói bản đã qua đủ nhóm thử.

## Tay cầm và ảnh trong game

Game tự nhận tay cầm. Dùng cần trái hoặc D-pad để đi; D-pad cũng dùng để chọn dòng trong bảng. A / Cross tương tác hoặc xác nhận, B / Circle quay lại, Y / Triangle mở túi, X / Square mở bản đồ. Hai nút vai trước đổi ô công cụ hoặc đổi trang túi; nhấn cần trái để chạy nhanh, nhấn cần phải hoặc Z để đổi góc nhìn rộng. Giữ cò phải để thao tác theo nhóm khi tương tác. Dùng --no-gamepad nếu muốn chỉ dùng chuột và bàn phím. Kiểm thử tự động dùng input tay cầm mô phỏng qua vòng game thật; chưa thử trên mẫu tay cầm vật lý.

Nhấn F2 để lưu một ảnh PNG của game trong screenshots, không chụp desktop và không ghi file save. Dùng python tools/qa.py --round6 để kiểm F2, tay cầm mô phỏng và lệnh sai bị từ chối trước khi mở game. Thêm --require-r6 khi đóng gói báo cáo đã qua đủ các nhóm thử.

## Xem lại việc cuối ngày

Đến giường sau khi trời tối. Nếu còn vụ thu hoạch chín hoặc sản phẩm trong chuồng chưa lấy, màn hình xác nhận hiện việc còn lại. Chọn tiếp tục làm để giữ nguyên ngày, hoặc đồng ý ngủ để bắt đầu sáng mới. Nếu không còn việc chờ thì ngủ ngay. Game tự lưu lúc ngủ trong chế độ chơi thường; demo không ghi save. Ảnh F2 có ngày và khu vực (Farm hoặc Town) trong tên.

python tools/qa.py --round7 kiểm tương tác giờ đi ngủ, save lúc sang mùa bằng hai tiến trình, ảnh bảng xem lại ở 1280×720 và 960×600 và cảnh tải cao camera chạy tại giới hạn 60 FPS (240 khung lấy mẫu). Ca giới hạn 60 FPS có ngưỡng riêng: trung bình ít nhất 57 FPS, p95 không quá 24 ms; không trộn với benchmark không giới hạn. Thêm --require-r7 vào lệnh đóng gói để yêu cầu nhóm kiểm tra này.

## Tạm dừng và bản Windows độc lập

Ngoài thế giới, nhấn **Esc** hoặc **B / Circle** để mở Pause. Menu có Resume, Guide, Save, Photo, Reduced motion và Save & Quit. Thời gian và di chuyển dừng khi menu mở. **F11** bật/tắt cửa sổ không viền. Chế độ demo vẫn không lưu tiến trình.

Lệnh python tools/qa.py --round8 thêm replay Pause, ảnh menu ở 960×600, phòng ghi đè save khi xác nhận ngủ, và thêm bài chạy 600 khung hình giới hạn 60 FPS ở 1080p. p95 có ngưỡng 24 ms; p99 và khung chậm nhất được ghi riêng nếu có.

Đóng gói với --require-r8 sẽ kiểm cả bản ZIP đã giải nén chỉ có file .exe và README. Công cụ chạy --version, --help và --test không mở game, không thêm file save hoặc tài nguyên ngoài, trước khi đặt ZIP vào dist/.

## Chạy thử vòng chơi từ đầu

Bộ QA python tools/qa.py --round9 dùng điều khiển mô phỏng qua vòng game thật để đi từ nhà tới ruộng, gieo sáu hạt, thu hoạch, đi qua cổng, bán một phần lúa, mua giống, quay về và ngủ tới sáng. Bài kiểm chỉ tăng nhanh thời gian chờ; nhân vật vẫn đi bộ qua địa hình, không dịch chuyển đến từng mục tiêu. Demo không lưu tiến trình. Kết quả có ảnh chợ và sáng hôm sau, cả hai 1280×720.

Bản đóng gói --require-r9 kiểm đúng phiên bản 0.9.0 từ ZIP chỉ có EXE và README, với ba lệnh headless trong thư mục mới không có tài nguyên dự án hay save.
