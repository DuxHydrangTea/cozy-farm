# Cozy Hollow Farm

Game nông trại 2D nhìn từ trên xuống, viết bằng Odin và `vendor:raylib`. Tất cả cảnh vật và giao diện được vẽ bằng hình học và chữ; không cần tải sprite, shader hay phông chữ ngoài.

## Chơi trên Windows

**Đã có bản ZIP:** giải nén, mở thư mục vừa giải nén và chạy `cozy_farm.exe`. Không cần cài Odin để mở bản `.exe`. Các bước sau chỉ cần khi muốn chạy từ mã nguồn.

1. Nếu chưa có Odin, tải từ [hướng dẫn chính thức của Odin](https://odin-lang.org/docs/install/). Trên Windows, cài Visual Studio Build Tools với **Desktop development with C++**, gồm MSVC và Windows SDK. Thêm thư mục Odin vào `PATH`, rồi mở PowerShell mới và chạy `odin version`. Bản phân phối Odin có sẵn `vendor:raylib`, không cần cài thêm Raylib.
2. Mở PowerShell ngay trong thư mục `cozy-farm`.
3. Chạy thử bản mã nguồn bằng Demo:

~~~powershell
odin run . -out:cozy_farm-demo.exe -- --demo
~~~

Hoặc biên dịch một bản phát triển để mở lại mà không cần biên dịch:

~~~powershell
odin build . -o:speed -out:cozy_farm-dev.exe
.\cozy_farm-dev.exe --demo
~~~

Git bỏ qua bản phát triển `cozy_farm-dev.exe`. Tên trong bản ZIP vẫn là `cozy_farm.exe`. Demo không đọc hay ghi tiến trình hoặc tùy chọn. Chỉ bỏ `--demo` khi muốn chơi có lưu; game dùng hồ sơ trong thư mục làm việc hiện tại.

Ví dụ thử cửa sổ 1920×1080: `.\cozy_farm-dev.exe --demo --width=1920 --height=1080`. Kích thước nhỏ nhất là 960×600; dùng `--help` để xem tham số, `--version` để xem phiên bản. `--reduced-motion` giảm chuyển động trang trí ngay từ lúc mở.

Mở bằng `--lang=vi` hoặc `--lang=en` để chọn ngôn ngữ cho lần chạy này, kể cả màn hình chọn hồ sơ. Muốn đổi lâu dài, đổi trong **F4** rồi chủ động lưu tuỳ chọn; cờ dòng lệnh không tự ghi đè thiết lập đã lưu.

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
| Esc hoặc B (tay cầm) | Đóng bảng đang mở; nếu đang chơi, mở menu tạm dừng |
| F11 | Bật/tắt chế độ cửa sổ không viền |
| F5 / F9 | Lưu / tải lại |
| F6 | Xuất một bản sao tiến trình; không thay save chính |
| F8 | Xem bản dự phòng; bấm lại theo nhắc trên màn hình để khôi phục |

Thanh công cụ mặc định: **1** tay không, **2** hạt lúa mì, **3** hạt dâu, **4** hạt dưa, **5** hạt bí, **6** phân bón, **7** lúa mì, **8** dâu, **9** dưa. Chọn nông sản để cho ăn theo ý mình; nếu không chọn, game dùng thức ăn phù hợp trong túi hoặc lúa mì. **Shift + chuột trái** ở một số hàng cửa tiệm để mua/bán theo nhóm; số lượng hiện trên dòng giao dịch. Giữ **Shift** hoặc **RT** cho đến khi thấy số lượng mới, rồi hãy xác nhận.

## Chơi nhanh bằng tiếng Việt

### Ngày đầu ở nông trại

Trại mới có **24 xu và 6 hạt lúa mì**.

1. Dùng **WASD** hoặc **phím mũi tên** để tới ruộng. Bấm **2** để chọn hạt lúa mì trên thanh công cụ mặc định. Bạn cũng có thể mở túi bằng **I**, chọn hạt rồi bấm **Enter**.
2. Đứng cạnh ô trống và bấm **E** để gieo. Lúa mì chín sau khoảng **84 giây ban ngày** ở cấp đầu. Khi ô hiện dấu **+**, đứng cạnh ô đó và bấm **E** để thu hoạch.
3. Đồng hồ trong game chạy từ **06:00 đến 23:59**. Trời tối lúc **20:00**, sau khoảng 8 phút chơi, và cây ngừng lớn. Đến cửa nhà sau chạng vạng, bấm **E** để ngủ. Nếu hiện bảng tổng kết, xác nhận để sang hôm sau.
4. Bấm **C** để xem lịch gieo trồng. Để cất hoặc lấy đồ, đứng gần rương bên trái lối vào nhà rồi bấm **B**.

### Đi chợ và giao hàng

Đến cổng nông trại, nhấn `E` để sang thị trấn. Đứng gần **Harvest Market** rồi nhấn `E` để mở chợ. Dùng phím lên/xuống chọn dòng, nhấn `Enter` để bán 1 đơn vị. Giữ `Shift` khi nhấn `Enter` để bán tối đa 5 đơn vị, tùy số hàng và sức chứa của túi tiền. Nhấn `Q` trong chợ nếu chỉ muốn xem giá.

Từ ngày 2, nhấn `G` để xem đơn giao hàng trong ngày. Đơn không bắt buộc. Nếu đủ hàng, đứng gần **Harvest Market** trong thị trấn và nhấn `Enter` hai lần trên bảng đơn để giao. Mỗi ngày chỉ giao được một đơn. Mở bảng không làm mất hàng.

Nhấn `U` để xem lịch lễ hội và gợi ý theo mùa. Bảng này chỉ để xem, không mua bán. Gần rương ở nông trại, nhấn `B` để cất riêng hàng muốn giữ. Chợ, đơn giao hàng và xưởng chỉ dùng đồ trong túi; nếu đã cất rương thì nhớ lấy ra trước.

**Tìm đồ, chuẩn bị đơn và so giá**

- **Trong túi (I → F):** gõ tên Anh hoặc Việt không cần dấu. Ví dụ, `seed wheat` hoặc `mi hat` tìm hạt lúa mì; tên khớp hoàn toàn đứng trước tên có chứa từ đó. **Home / End** tới đầu/cuối, **Page Up / Page Down** nhảy 7 kết quả, **Ctrl + Backspace** hoặc nút **Xóa** xóa ô tìm (tối đa 32 ký tự đã chuẩn hóa). **Enter** chỉ đưa con trỏ về món trong túi, không trang bị hay lấy từ rương.
- **Đơn giao (G):** khi thiếu hàng, bảng ghi cần thêm bao nhiêu và có thể lấy mấy món từ rương. Khi đủ hàng, xem số hàng và xu còn lại sau giao. So phần thưởng với giá chợ cho *cùng số lượng*, xem trước mặt hàng, số lượng và cấp mở của đơn ngày mai. Xem trước không nhận đơn và không di chuyển đồ.
- **Bảng giá (Tab tại Harvest Market):** lăn chuột để đổi mặt hàng. Dòng **Lô** dùng toàn bộ số món đó trong túi, không tính đồ cất rương. Ví dụ, 6 món tăng 2 xu/món thì lô tăng 12 xu nếu chờ. Giá dự báo không phải lệnh bán: cảnh báo túi xu tính cả lô, và game không tự bán khi đến ngày.

### Điều khiển và tìm đường

- **Bảng điều khiển:** Nhấn **F** hoặc **RB + B** khi đang chơi. **F1** hoặc **Start** mở Cẩm nang; **V** mở hướng dẫn nhập môn tiếng Việt. **Esc** hoặc nút **B** trên tay cầm đóng bảng đang mở. Ở cạnh nhà nông trại, **LB + B** mở rương, không phải bảng điều khiển.
- **Ghim điểm đến:** Đóng Cẩm nang nếu đang mở, rồi nhấn **M** hoặc **X** để vào Bản đồ. Bấm vào biểu tượng địa điểm, hoặc dùng phím mũi tên rồi **Enter**. Với tay cầm, dùng **D-pad** rồi **A**. Bấm lại biểu tượng đã ghim hoặc nhấn **C** trong Bản đồ để bỏ ghim.
- **Ghim quầy tiếp theo:** Từ Bản đồ mở Lộ trình đi chợ bằng **T / LT**. Trong lộ trình, **M / LB + X** hoặc nút **Ghim tiếp** chỉ ghim quầy chưa đánh dấu đầu tiên. Thêm quầy, đổi thứ tự hay xem thời gian đến không tự ghim. Ra màn chơi, dùng chỉ đường riêng nếu muốn; nhân vật không tự đi.
- **Hiện đường đi:** Khi đã trở lại màn chơi, nhấn **N** hoặc **LB + X** để bật/tắt đường chấm dẫn đến điểm đang ghim. Đây chỉ là chỉ dẫn; nhân vật không tự di chuyển.
- **Chọn đúng đối tượng ở gần:** Nhấn **Tab / Shift + Tab** để chọn lần lượt. Trên tay cầm, giữ **LB** rồi nhấn **A** để mở bảng chọn; dùng **LB/RB** để đổi mục. Bấm nút **Use**, nhấn **E/Enter** hoặc **A** để chỉ thao tác trên đối tượng đang chọn. **Esc/B** hủy.
- **Tập chơi không đụng bản lưu:** Chạy `.\cozy_farm.exe --practice` trong PowerShell để mở các bài tập. Trong màn chơi tập, nhấn **P** hoặc **RB + A** để mở lại bảng bài tập. Chế độ tập không đọc hay ghi tiến trình nông trại.

### Hiển thị và chụp ảnh

- **Photo Studio:** Nhấn **O** để mở; **Tab** hoặc **RB** để đổi chủ thể; **T** hoặc **LB** để xem thử ánh sáng khác. Giờ trong game tạm dừng và không đổi khi thử ánh sáng. Nhấn **H** để ẩn hoặc hiện hướng dẫn; **F2** hoặc **A** lưu ảnh PNG không có giao diện vào thư mục `screenshots` trên máy. **F11** đổi cửa sổ không viền ngay trong Studio. Nếu bấm chụp cùng lúc với F11 hoặc lúc đổi kích thước, ảnh đợi khung hình ở kích thước mới ổn định; thu nhỏ hoặc tạm dừng vì mất tiêu điểm sẽ hủy ảnh đang chờ.
- **Dễ nhìn hơn:** Nhấn **Z** để bật hoặc tắt góc nhìn rộng, **F7** để bật hoặc tắt giảm chuyển động. Trong **F4**, chọn **High contrast** để tăng tương phản hoặc chọn **Tiếng Việt** để đổi ngôn ngữ cho một phần giao diện. Nhấn **V** để mở hướng dẫn tiếng Việt.
- **Đổi cửa sổ:** Mặc định, game tạm dừng khi bạn chuyển sang cửa sổ khác. Khi quay lại, nhấn **Enter**, nút **A** hoặc nhấp chuột để tiếp tục. Muốn game vẫn chạy khi đổi cửa sổ, khởi động với `--keep-running-unfocused`.

### Lưu tiến trình và hồ sơ

Mặc định là hồ sơ chính. Dùng `--choose-farm` để chọn hoặc nhập tên; `--profile=garden` mở thẳng hồ sơ riêng `garden`.

- **F5** lưu tiến trình. **F6** xuất bản sao riêng, giữ nguyên tệp chính và bản dự phòng.
- **F8** kiểm tra bản dự phòng. Nếu có lời nhắc, nhấn **F8** lần nữa để khôi phục. Trò chơi kiểm tra lại trước khi ghi, không đè tệp chính còn tốt.
- **F9** nạp lại bản lưu, có thể mất phần chưa lưu. **F10** xem hồ sơ hiện tại, không chuyển hồ sơ.
- **F12** xem tình trạng bản lưu; **Tab/RB** đối chiếu phiên đang chơi, tệp chính và bản dự phòng. Bảng chỉ để xem; đóng bằng **F12** hoặc **Esc/B**.

Trong **F4**, chọn **Save options on this computer / Lưu tùy chọn trên máy này** để ghi tùy chọn dùng chung giữa các hồ sơ, không phải tiến trình. Demo không đọc hay ghi tiến trình hoặc tệp tùy chọn; cài đặt chỉ áp dụng trong lượt này.

Mở bản V1–V4 không sửa tệp. Lần đầu ghi V5 giữ nguyên bản cũ trong `.bak`; các lần lưu sau có thể thay bản dự phòng.

Khi cập nhật mã qua Git, để nguyên `cozy-save.json` dù tệp đã được theo dõi; không đưa thay đổi tiến trình vào commit.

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

Có **6 ô đất ban đầu**, mở rộng qua **4 cấp** đến **36 ô đất**; tổng sức chứa tối đa **20 vật nuôi**. Tỷ lệ bón phân và thời gian lớn nằm cạnh bảng cây trồng; `PRICE_SCALE` trong `src/cozy_farm/config.odin` là hệ số giá chung.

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

**Phát lại và thử tay là hai việc khác nhau.** Replay kiểm tra thao tác đã lập trình trên tiến trình và hồ sơ mẫu; ảnh PNG cho xem khung hình tạo ra, không chứng minh đã thử phím hay tay cầm thật. Để thử tay, dùng `--demo` hoặc một hồ sơ thử riêng, mở Studio, dùng **F11** rồi chụp **F2/A** và mở ảnh để xem khung hình và kích thước. Thử chuyển bàn phím ↔ tay cầm ở 960×600 lẫn 1280×720, rồi ghi kết quả thử tay riêng với báo cáo replay. Không dùng hồ sơ chơi thật cho bài thử ghi lưu.

Cần ZIP để chạy thử trên Windows x64? Dùng báo cáo QA xanh vừa tạo:

~~~powershell
python tools/package.py "qa-results/MA-LUOT/report.json" --manifest
~~~

Bản đóng gói thử trong `dist/` chứa đúng file chạy từ lượt test và README; không mang theo save, ảnh, log hay thư mục kết quả QA. `--manifest` tạo thêm một file kiểm tra SHA-256 bên ngoài ZIP; `--require-extended` chỉ đóng gói báo cáo đã qua bộ thử mở rộng.

## Cấu trúc và hướng mở rộng

- `main.odin` và `odin_test_forwarders.odin` ở thư mục gốc giữ các lệnh chạy, build và test hiện có. Chạy các lệnh từ thư mục gốc, không chuyển vào thư mục mã nguồn.
- `src/cozy_farm/main.odin`, `world.odin`: cửa sổ, điều khiển, camera và di chuyển.
- `src/cozy_farm/config.odin`, `data.odin`, `state.odin`, `weather.odin`: quy tắc, bảng dữ liệu, tiến trình và dự báo.
- `src/cozy_farm/farm.odin`, `animals.odin`, `shop.odin`: trồng trọt, vật nuôi, giao dịch và nâng cấp.
- `src/cozy_farm/npc.odin`, `render.odin`, `save.odin`: dân làng, hình ảnh và lưu JSON.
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

Ngoài thế giới, nhấn **Esc** hoặc **B / Circle** để mở Pause. Menu có Resume, Guide, Save, Photo, Reduced motion và Save & Quit. Thời gian và di chuyển dừng khi menu mở. **F11** bật/tắt cửa sổ không viền. Chế độ demo vẫn không lưu tiến trình. Nếu **Save & Quit** không lưu được, game vẫn mở để bạn thử lại hoặc chủ động chọn thoát không lưu.

Lệnh python tools/qa.py --round8 thêm replay Pause, ảnh menu ở 960×600, phòng ghi đè save khi xác nhận ngủ, và thêm bài chạy 600 khung hình giới hạn 60 FPS ở 1080p. p95 có ngưỡng 24 ms; p99 và khung chậm nhất được ghi riêng nếu có.

Đóng gói với --require-r8 sẽ kiểm cả bản ZIP đã giải nén chỉ có file .exe và README. Công cụ chạy --version, --help và --test không mở game, không thêm file save hoặc tài nguyên ngoài, trước khi đặt ZIP vào dist/.

## Chạy thử vòng chơi từ đầu

Bộ QA python tools/qa.py --round9 dùng điều khiển mô phỏng qua vòng game thật để đi từ nhà tới ruộng, gieo sáu hạt, thu hoạch, đi qua cổng, bán một phần lúa, mua giống, quay về và ngủ tới sáng. Bài kiểm chỉ tăng nhanh thời gian chờ; nhân vật vẫn đi bộ qua địa hình, không dịch chuyển đến từng mục tiêu. Demo không lưu tiến trình. Kết quả có ảnh chợ và sáng hôm sau, cả hai 1280×720.

Bản đóng gói --require-r9 kiểm đúng phiên bản 0.9.0 từ ZIP chỉ có EXE và README, với ba lệnh headless trong thư mục mới không có tài nguyên dự án hay save.

## Lịch nông trại và kiểm tra save

- **C** mở lịch, để xem mùa, lịch bán giống và các mốc thay đổi nông trại.
- **F12** mở bảng sức khỏe tiến trình hoặc bản dự phòng. Xem bảng không thay file save.
- Bộ kiểm thử R10 chụp bình minh, ban ngày, chạng vạng và nửa đêm; kiểm hai menu ở 720p lẫn cửa sổ 960×600.

## Kiểm thử qua đêm và tiếp tục từ checkpoint

Chạy từ thư mục bản thử hoặc thư mục mã nguồn đã chứa các công cụ này. Bước đầu mặc định chỉ kiểm thử không mở game, không đóng gói:

~~~powershell
python tools/overnight.py --checkpoint r10-night --deadline 2026-12-18T06:00:00+07:00
~~~

Khi máy sẵn sàng cho các cửa sổ thử ngắn, tiếp tục từ lần kiểm trước. Chỉ thêm --package nếu muốn dựng ZIP thử sau khi tất cả kiểm tra đạt:

~~~powershell
python tools/overnight.py --resume r10-night --allow-graphics --package
python tools/overnight.py --status r10-night
~~~

Checkpoint và log nằm trong qa-results/overnight/. Khóa dùng chung giúp các runner có hỗ trợ khóa không tranh cùng một phiên đồ họa. Tránh đồng thời chạy bộ test cũ không có khóa. Nếu máy không có phiên đồ họa, kết quả headless vẫn dùng để chẩn đoán nhưng không được xem là bản phát hành. Công cụ giữ lỗi và log của mỗi lần chạy; các tệp mã nguồn, công cụ, mẫu và README phải giữ nguyên để dùng lại kết quả cũ.

Mỗi đợt kiểm tra viết và mở save giả trong thư mục mới dưới qa-results/, không dùng save trong thư mục chơi. ZIP chỉ gồm EXE và README; trước khi tạo bản thử, công cụ kiểm phiên bản, mã kiểm toàn vẹn và chạy lại ba lệnh headless từ đúng hai tệp đã giải nén. Không tự thay file chạy trong dự án chính.

## Tùy chọn nhìn và ủ phân

**F4** mở tùy chọn hiển thị; tương phản cao, giảm chuyển động, góc rộng và chỉ số FPS có thể đổi ngay. Chỉ nút lưu tùy chọn mới ghi cozy-options.json, tách khỏi tiến trình nông trại. Demo không ghi tùy chọn.

Gần xưởng, nhấn **K** để ủ nông sản dư thành phân bón. Mỗi công thức hiển thị số nguyên liệu cần và lượng phân nhận được; hãy giữ lúa cho chuồng. Có thể giữ Shift hoặc cò phải để làm theo nhóm khi đủ nguyên liệu.

Bộ QA --round11 kiểm tệp tùy chọn riêng, thử K/F4 bằng input thật, chụp hai bảng ở 720p/960×600 và tương phản cao ở 720p/1080p. Đóng gói --require-r11 yêu cầu các ca đó và chạy lại 0.11.0 từ ZIP sạch.

## Đồ chế biến mới và tiến trình V3

Xưởng và bảng hướng dẫn món chế biến cho xem các món mới từ cây trồng và sản phẩm nông trại. Công thức và số lượng hiển thị trong game; xem hướng dẫn không trừ nguyên liệu hay tiền.

Bản này đọc V1 hoặc V2 mà không sửa khi mở. Khi bấm lưu bằng bản mới, file chính được ghi theo V3 và giữ nguyên byte của bản cũ ở .bak. Các tùy chọn hiển thị vẫn nằm ngoài file tiến trình. Bộ QA --round12 thử cả V1→V3 và V2→V3 bằng hai tiến trình riêng trên mẫu tổng hợp, rồi chụp bảng món ở 720p/960×600. Bật --require-r12 để yêu cầu toàn bộ kiểm tra trên và bản ZIP 0.12.0.

## Gán nhanh dụng cụ và hạt hiếm

Mở túi, chọn một hạt giống, loại thức ăn phù hợp hoặc phân bón rồi giữ **Shift** và bấm **2–9** để gán vào ô tương ứng. Trên tay cầm, giữ cò phải và bấm A/Cross để gán vào ô đang chọn. Ô 1 luôn là tay không. Gán không làm mất vật phẩm. **Backspace** trong túi đưa thanh về mặc định.

Nếu muốn giữ cách bố trí cho lần mở sau, lưu tùy chọn trong **F4**. Đây là tùy chọn V2 riêng, không làm đổi định dạng tiến trình V3. Demo không ghi tùy chọn. Bộ --round13 kiểm in-game các thao tác trên, chụp túi đã gán ở 720p/960×600 và xác minh chính xác mẫu tùy chọn của phiên bản tương lai không bị sửa. --require-r13 kiểm tiếp bản ZIP 0.13.0.

## Hồ sơ nông trại (0.14)

Mở trò chơi như cũ để dùng hồ sơ chính `cozy-save.json`. Muốn tách một lượt chơi, mở `.\cozy_farm.exe --profile=greenhouse` trong PowerShell. Tên dùng từ 1 đến 24 ký tự, chỉ gồm chữ thường a-z, số và dấu gạch nối. Tên `main` vẫn chỉ hồ sơ chính; tên sai sẽ bị từ chối trước khi mở cửa sổ.

Tiến trình (V3), bản dự phòng và bản sao của mỗi hồ sơ có tên tách riêng dưới `profiles/`; tùy chọn hiển thị vẫn dùng chung. **F10** mở tổng quan chỉ đọc về luống, chuồng và túi; **F12** xem tình trạng lưu của hồ sơ hiện tại. Demo không đọc hoặc tạo tiến trình.

Bộ QA `--round14` thử tên sai, đường dẫn chuyển hướng, hai lần thoát thật với hồ sơ mẫu độc lập, bản dự phòng giữ nguyên byte, và giao diện 720p/960x600. `--require-r14` yêu cầu toàn bộ bộ kiểm thử và bản ZIP phiên bản 0.14.0.

## Hướng dẫn tiếng Việt (0.15)

Nhấn **V** khi đang chơi để mở hướng dẫn có dấu. Ba mục **Ngày đầu**, **Chợ và xưởng**, **Lưu và hồ sơ** giải thích trồng và thu hoạch lứa đầu, mua bán và chế biến, cùng cách lưu, xem tình trạng và xuất bản sao. Dùng phím trái/phải hoặc bấm tên mục để đổi mục; **V** hoặc **Esc/B** để đóng. Hướng dẫn mở riêng và không đổi tiến trình. Dùng **F4** để bật tiếng Việt cho các phần giao diện đã dịch.

Bộ QA --round15 kiểm phím mở/đóng, ba mục, bề rộng và dấu tiếng Việt, tách biệt file lưu, và sáu ảnh gốc 720p/960x600. --require-r15 yêu cầu toàn bộ kiểm thử và bản ZIP phiên bản 0.15.0.

## Góc chụp ảnh Photo Studio (0.16)

Nhấn **O** ngoài các bảng để mở Photo Studio. Di chuyển góc nhìn bằng WASD, phím mũi tên hoặc cần điều khiển. Cuộn chuột, nhấn **- / =**, hoặc dùng **- / +** trên bàn phím số để thu phóng; **Home** đưa góc máy về lúc mở Studio; **Tab/RB** chọn điểm ngắm, **T/LB** đổi ánh sáng xem trước, **H** ẩn hay hiện khung ngắm. **O**, **Esc** hoặc **B** quay về góc nhìn cũ. Trò chơi không chạy giờ nông trại trong chế độ này.

Chỉ khi bấm **F2/A** trong Studio mới lưu một PNG không dính khung ngắm trong thư mục screenshots của bạn. Ảnh Studio có chữ studio trong tên; **F2** ngoài Studio vẫn chụp như cũ. Tất cả ảnh đều lưu cục bộ, không gửi đi và không đổi tiến trình.

Bộ QA --round16 kiểm tên ảnh không ghi đè, từ chối đường dẫn chuyển hướng, chụp ảnh thật khi thao tác, và khung ngắm/bản sạch ở 720p/960x600. --require-r16 kiểm bản ZIP 0.16.0.

## Lễ hội cuối mùa (0.17)

Nhấn **U** hoặc giữ **LB** rồi bấm **RB** từ cảnh chơi để xem bảng lễ hội. Lễ hội diễn ra ở đài phun nước trong thị trấn vào ngày 7 của mỗi mùa, từ 09:30 đến trước 18:15 giờ trong game. Bảng mở được cả ngoài ngày lễ. Xem lịch, lời nhắc trồng trọt và thông tin chợ mà không tốn phí, mua bán hay đổi giá. **U** hoặc **Esc/B** để đóng.

Bộ QA --round17 kiểm giờ mở/đóng, bốn mùa và vòng lặp qua đông; thử bảng chỉ đọc và chụp quảng trường, bảng xuân và bảng đông ở 720p/960x600. --require-r17 kiểm bản ZIP 0.17.0.

## Đơn giao hàng hằng ngày (0.18)

Từ ngày 2, nhấn **G** để xem đơn giao hàng tùy chọn. Bảng cho biết mặt hàng, số lượng và tiền nhận. Đến quầy Harvest Market trong thị trấn với đủ hàng, bấm **Enter/A** để xem lại, rồi bấm lần nữa mới giao. Không tốn hàng khi chỉ xem. Mỗi ngày chỉ giao một lần, và không bắt buộc tham gia. **F5** lưu sau khi giao; gốc và bản dự phòng tuân theo hồ sơ hiện tại.

Tiến trình hiện dùng V4 để ghi ngày giao gần nhất. Mở file V1, V2 hoặc V3 không ghi đè; khi lưu V4 lần đầu, bản cũ được giữ nguyên byte trong .bak. Tùy chọn hiển thị vẫn là V2.

Bộ QA --round18 kiểm ba bước đơn hàng (sẵn sàng, xác nhận, đã giao) ở 720p/960x600, đổi hàng và tiền đúng mức, từ chối giao trùng ngày và chuyển V1/V2/V3 sang V4. --require-r18 kiểm bản ZIP 0.18.0.

## Đường đi bộ đến điểm ghim (0.19)

Mở **M** và ghim nơi muốn tới. Nhấn **N** trong cảnh chơi để bật hoặc tắt dãy chấm chỉ đường. Dãy chấm đi vòng qua vật cản, chỉ tới cổng nếu đích ở khu bên kia và sẽ tính lại sau khi bước qua. Chỉ đường không tự di chuyển nhân vật. Nếu không tìm được lối, điểm ghim vẫn ở trên bản đồ.

Dãy chấm chỉ tồn tại trong lượt đang chơi, không ghi vào tiến trình V4. Bộ QA --round19 kiểm đường vòng qua nhà, ao, quầy và đài phun; kiểm bật/tắt chỉ đường, qua cổng, giữ nguyên file lưu, và so ảnh cùng cảnh có/không có dãy chấm ở 720p/960x600. --require-r19 kiểm bản ZIP 0.19.0.

## Rương đồ cạnh nhà (0.20)

Đứng gần rương cạnh nhà nông trại, nhấn **B** (tay cầm: **LB + B**). Dùng **Tab/RB** đổi nhóm, **trái/phải** chọn cất/lấy, **Q/LB** chọn 1, tối đa 5 hoặc tối đa có thể chuyển. Xem trước số lượng rồi bấm **Enter/A** (hoặc bấm nút chuyển) mới di chuyển. Rương chứa tối đa 999 mỗi mặt hàng và tách riêng với túi; trồng, cho ăn, nấu và bán vẫn lấy đồ trong túi. **Esc** hoặc **B trên tay cầm** đóng bảng, **F5** lưu; Demo không lưu.

Tiến trình V5 thêm nội dung rương và giữ riêng cho mỗi hồ sơ. Tiến trình V1–V4 mở với rương trống, không ghi đè khi mở; khi bấm lưu theo V5, bản gốc cũ giữ nguyên trong .bak. QA --round20 kiểm hai hồ sơ rương độc lập, lưu/mở lại trong tiến trình riêng và cảnh/cất/lấy ở 720p/960x600. --require-r20 kiểm bản ZIP 0.20.0.

## Chọn rõ mục tiêu tương tác (0.21)

Nhấn **Tab** ngoài các bảng (tay cầm: **LB + A**) để hiện Focus Assist. Chỉ các mục tiêu trong tầm mới xuất hiện. **Tab/Shift+Tab** hoặc **RB/LB** để chuyển mục tiêu. Vạch vàng và tên trên bảng cho biết bạn sắp tương tác với gì. **Enter/E** hoặc **A** dùng mục tiêu hiện tại; **Esc/B** hủy. Duyệt danh sách không sử dụng đồ. Nếu đang giữ Shift, xác nhận vẫn chỉ tương tác với đúng một mục tiêu.

Vị trí đang chọn và bảng Focus Assist không được lưu. QA --round21 kiểm khoảng cách, nhãn, hủy, xác nhận chính xác và tiến trình V5 không bị thay đổi khi chỉ xem. Hai cỡ ảnh 720p/960x600 xác minh vạch đánh dấu chuyển đúng hai ô và biến mất khi hủy. --require-r21 kiểm bản ZIP 0.21.0.

## Kiểm tra khung hình ngoài màn hình (0.22)

Trò chơi bỏ qua một số cảnh vật nằm hẳn ngoài khung nhìn. Vật cản và cách chơi không đổi; không cần bật cài đặt nào. --round22 chụp cặp ảnh trước/sau của nông trại, thị trấn có lễ hội, và ban đêm ở chế độ tương phản cao. Bộ kiểm tra đối chiếu từng pixel ở cả 720p và 960x600. --require-r22 yêu cầu cả hai mức phân giải và bản ZIP 0.22.0.

## Xem tình trạng vật nuôi (0.23)

Nhấn **Y** từ cảnh chơi (tay cầm: **RB + Y**) để mở bảng chăm sóc. Dùng mũi tên lên/xuống hoặc bấm theo loài để xem số con đói, đang cho sản phẩm, có thể thu hoạch và điều kiện mở chuồng. Bảng kiểm thức ăn trong **túi** (không tính rương), chỗ trống để nhận cả sản phẩm lẫn phân bón, và liệu vật nuôi làm xong trước khi trời tối hay phải chờ sáng.

Bảng chỉ đọc, không cho ăn hoặc thu hoạch tự động. Đến đúng chuồng hoặc tổ ong và bấm **E** để thao tác; **Y** hoặc **Esc/B** để đóng bảng. QA --round23 kiểm dự báo, thực phẩm, sức chứa, vị trí chuồng và tiến trình V5 không đổi khi xem; chụp cảnh sẵn sàng/sáng mai/khóa ở 720p và 960x600. --require-r23 kiểm bản ZIP 0.23.0.

## Giao diện tiếng Việt tùy chọn (0.24)

Giao diện mặc định vẫn là tiếng Anh. Mở **F4**, chọn **Interface language / Tiếng Việt** để xem ngay các phần đã dịch, gồm bảng HUD, tùy chọn, tạm dừng và các tiêu đề lịch/chợ. Có thể chuyển lại ngay; chỉ chọn **Lưu tùy chọn trên máy này** mới ghi vào cozy-options.json. Một số nội dung game vẫn bằng tiếng Anh. Hướng dẫn **V** vẫn mở riêng.

Tùy chọn hiện dùng V3, giữ được các cài đặt và phím tắt cũ. Ngôn ngữ không nằm trong tiến trình V5 và không đổi hồ sơ nông trại. QA --round24 kiểm tùy chọn cũ, xác nhận lưu riêng và 12 ảnh giao diện. --require-r24 kiểm bản ZIP 0.24.0.

## Nông trại tập chơi (0.25)

Mở từ PowerShell bằng `.\cozy_farm.exe --practice`. Có bốn bài tập: gieo và thu hoạch; bán đồ tại chợ; về nhà và xem lại việc còn dang dở trước khi ngủ; cho gà ăn và thu trứng. Trong màn chơi tập, nhấn **P** hoặc **RB+A** để mở lại bảng. Nhấn **Enter/A** hoặc bấm bài để bắt đầu; chỉ khi bắt đầu hoặc chơi lại bài, nông trại mẫu mới được đặt lại.

Chế độ này không đọc, ghi hoặc xuất tệp tiến trình, không đọc hay ghi tệp tùy chọn và không kết hợp với `--profile`. Bấm **P** trong lượt chơi bình thường không chuyển sang tập chơi. QA --round25 kiểm tra nguyên byte tệp mẫu, 4 bài tập, lệnh sai bị chặn và ảnh 720p/960x600. --require-r25 kiểm bản ZIP 0.25.0.

## Tra cứu phím trong trò chơi (0.26)

Nhấn **F** từ cảnh chơi (tay cầm: **RB + B**) để xem bảng phím. Bốn mục gồm di chuyển, nông trại, thị trấn, và lưu/tùy chọn. Dùng trái/phải, **Tab**, **LB/RB** hoặc bấm tên mục để chuyển; **F** hoặc **Esc/B** để đóng.

Đây chỉ là bảng tra cứu, không thao tác lên nông trại. Trong lúc mở bảng, **F5/F6/F8/F9** không lưu, xuất, khôi phục hay tải lại. QA --round26 kiểm thao tác bàn phím, phạm vi của các phím và bốn mục ở 720p/960x600. --require-r26 kiểm bản ZIP 0.26.0.

## Khi hai cửa sổ cùng ghi lưu (0.27)

Các bản game hỗ trợ tính năng này trong cùng phiên Windows không ghi đồng thời. Nếu bạn gặp thông báo cửa sổ khác đang ghi, hãy chờ cửa sổ đó xong rồi thử lại. Khi bản gốc đã thay đổi, bản đang mở không ghi đè lên bản mới; xem **F12** để kiểm tra. Tùy chọn V3 và tiến trình V5 vẫn tách riêng.

QA --round27 chạy hai tiến trình Windows thật trên mẫu thử: đang bận không đổi byte hay tạo .bak; khi hết bận, ghi mới giữ nguyên bản trước và từ chối lượt ghi đã cũ. Cơ chế này không đồng bộ giữa các máy, hoặc với các bản game chưa hỗ trợ. --require-r27 kiểm bản ZIP 0.27.0.

## Kiểm thử các thao tác liên quan nhau (0.28)

Bản này không thêm thao tác chơi. Nó thêm 20 bài kiểm tra cách gieo trồng, chợ, chỉ đường, lưu và góc nhìn phối hợp với nhau. Các bài chạy không mở cửa sổ, không ghi tiến trình hay tùy chọn và cũng nằm trong bộ --test. --round28 kiểm chính xác 20 tình huống và --require-r28 kiểm bản ZIP 0.28.0.

## Tạm dừng khi chuyển cửa sổ (0.29)

Khi rời cửa sổ game ở lượt chơi thường, thời gian và thao tác tạm dừng. Quay lại, thả phím di chuyển rồi bấm **Enter/A** hoặc nhấp chuột thêm lần nữa để tiếp tục. Cú bấm quay lại không vừa tiếp tục vừa thực hiện thao tác khác. Nếu đang xác nhận giao hàng, khôi phục hoặc chụp ảnh, hãy làm lại bước xác nhận sau khi trở về. Thêm --keep-running-unfocused khi chạy game nếu muốn nông trại vẫn chạy khi đang ở cửa sổ khác.

QA --round29 kiểm trạng thái rời cửa sổ/quay lại/tiếp tục bằng trạng thái mô phỏng, không giành quyền điều khiển cửa sổ hệ thống. --require-r29 kiểm bản ZIP 0.29.0.

## Focus Assist: chỉ hiện mục tiêu đang chọn (0.30)

Khi bật Focus Assist, game chỉ đánh dấu mục tiêu bạn đang chọn và hiện thao tác sẽ thực hiện. Các nút trên thẻ bấm được bằng chuột; bấm ra ngoài không thay đổi nông trại. Nếu mục tiêu không còn trong tầm, **Use** không tự chuyển sang mục khác. Khi đóng thẻ, dấu nhắc tương tác thường hiện lại.

QA --round30 so ảnh cùng góc nhìn trước và sau khi tắt Focus ở 720p/960x600, kiểm vạch vàng duy nhất và nút dùng bấm được. --require-r30 kiểm bản ZIP 0.30.0.

## Kiểm tra tổ hợp nút tay cầm (0.31)

Bản này bổ sung 20 bài kiểm tra tay cầm mô phỏng trong cửa sổ game. Ví dụ, **LB+B** gần nhà chỉ mở rương thay vì Pause, **LB+Y** mở đơn giao hàng thay vì túi, và **RB+B** mở bảng tra cứu. Các bài cũng kiểm tắt tay cầm, không đổi tiến trình và không tạo ảnh hay tùy chọn. Không khẳng định đã thử trên thiết bị tay cầm thật. --round31 kiểm cả 20 thao tác; --require-r31 kiểm bản ZIP 0.31.0.

## Chọn hồ sơ trước khi vào game (0.32)

Chạy `.\cozy_farm.exe --choose-farm` để mở bảng chọn nông trại. **Main farm** là hồ sơ chính. Dùng lên/xuống hoặc bấm để chọn; **Tab/RB** chuyển sang ô nhập tên, dùng 1–24 chữ a-z, số hoặc dấu gạch nối. **Enter/A** mới vào nông trại; **Esc/B** thoát mà không mở tiến trình. Danh sách chỉ hiện tên và có giới hạn; nếu bạn biết tên hồ sơ, có thể nhập trực tiếp.

Lệnh --choose-farm không kết hợp với --profile, --demo hoặc --practice. Mỗi hồ sơ có bản lưu và dự phòng riêng. QA --round32 kiểm chọn tên, từ chối đường dẫn chuyển hướng, thoát không lưu và ba ảnh của bảng chọn ở cả hai kích thước. --require-r32 kiểm bản ZIP 0.32.0.

## So sánh bản lưu chính và dự phòng (0.33)

Mở **F12**, bấm **Tab/RB** để so sánh lượt đang chơi, bản lưu chính và dự phòng. Bảng cho biết ngày, cấp, tiền, mảnh đất đã gieo, vật nuôi, túi, rương và lần giao hàng. Dữ liệu không hợp lệ không hiện số liệu. Bảng chỉ đọc, không lưu, xuất, khôi phục hay tải lại. Bấm **Tab/RB** để về tóm tắt hoặc **F12/Esc/B** để đóng.

QA --round33 kiểm 17 quy tắc dữ liệu, 6 thao tác và sáu ảnh tổng cộng ở 720p/960x600. --require-r33 kiểm bản ZIP 0.33.0.

## Đối chiếu nhịp khung hình (0.34)

Không có thay đổi cách chơi. Trong mã nguồn, tools/pace_compare.py có thể đo A/B/A: bản đối chứng, bản cần kiểm tra, rồi đối chứng lại. --verify-only chỉ đối chiếu báo cáo và mã băm của tệp, không mở game. Kết quả chẩn đoán không thay cho kiểm thử phát hành, và không tự xác định nguyên nhân.

QA --round34 kiểm logic báo cáo, dữ liệu đo, ảnh, nguồn gốc và từ chối tệp bị sửa. --require-r34 kiểm bản ZIP 0.34.0.

## Giữ nhịp khung hình trên Windows (0.35)

Game dùng bộ hẹn giờ của riêng ứng dụng nếu Windows hỗ trợ, và quay về giới hạn Raylib nếu không. Game không đổi cài đặt Windows. Bấm **F3** xem chế độ App timer/Raylib cap. Mục tiêu 60 FPS không phải cam kết trên mọi máy.

QA --round35 kiểm 14 quy tắc thời gian và ghi lại bộ hẹn giờ thực tế trên hai lần đo 240/600 khung ở 1080p. Ngưỡng giữ nguyên: FPS trung bình tối thiểu 57, p95 tối đa 24 ms. --require-r35 kiểm bản ZIP 0.35.0.

## Kiểm tra thao tác chuột (0.38)

QA --round38 thêm 20 thao tác chuột mô phỏng ở nông trại, chợ, bản đồ, bảng lưu và góc nhìn. Bài kiểm chứng chỉ thao tác đúng mục tiêu, không bấm xuyên bảng và không ghi tệp. --require-r38 kiểm bản ZIP 0.38.0.

## Xem trước giá bán ở chợ (0.39)

Mở **Harvest Market** và bấm **Tab/RB** để xem giá bán hôm nay và sáu ngày tiếp theo. Dùng trái/phải để chọn mặt hàng. Bảng phân biệt vụ gieo với giá bán của hàng đã thu hoạch, không bán hàng hay đổi giờ. Dùng **Esc/B** để về chợ. Giá chợ khác với tiền thưởng giao hàng.

QA --round39 kiểm 23 quy tắc giá, mùa vụ và tiến trình; 6 thao tác và sáu ảnh ở 720p/960x600. --require-r39 kiểm bản ZIP 0.39.0.

## Thêm bảng tiếng Việt (0.40)

Chọn **Tiếng Việt** trong **F4** để xem thêm nội dung dịch trong rương, chăm sóc vật nuôi, tra cứu phím, so sánh bản lưu và giá chợ. Chỉ chọn **Lưu tùy chọn trên máy này** nếu muốn giữ cài đặt. Tiếng Anh vẫn là mặc định; thay đổi ngôn ngữ không đổi tiến trình.

QA --round40 kiểm 34 quy tắc chữ và bố cục, 10 ảnh giao diện và không ghi tệp trong lúc chụp. --require-r40 kiểm bản ZIP 0.40.0.

## Giảm tải khi rời cửa sổ (0.41)

Nếu game đang tạm dừng vì bạn chuyển sang cửa sổ khác, mục tiêu vẽ giảm xuống 30 FPS. Quay lại cửa sổ sẽ khôi phục mục tiêu 60 FPS; nông trại vẫn đợi bạn xác nhận tiếp tục. Dùng **--keep-running-unfocused** để giữ cách chơi khi đổi cửa sổ. Đây là mục tiêu, không phải cam kết tốc độ đo được.

QA --round41 kiểm 16 quy tắc chuyển nhịp và giữ nguyên hai lần đo native mục tiêu 60 FPS. --require-r41 kiểm bản ZIP 0.41.0.

## Việt hóa màn bắt đầu và bảng xem nhanh (0.42)

Tùy chọn **Tiếng Việt** bổ sung bảng tập chơi, đơn giao hàng, lễ hội và tình trạng bản lưu. Trong màn **--choose-farm**, nhấn **F4** hoặc bấm nút ngôn ngữ để xem tiếng Việt tạm thời. Việc này không chọn nông trại, mở bản lưu hay ghi tùy chọn.

QA --round42 kiểm 23 quy tắc và 10 ảnh chính xác ở 720p/960x600. --require-r42 kiểm bản ZIP 0.42.0.

## Ghim đích từ bảng đang xem (0.43)

Trong bảng giao hàng, lịch, chăm sóc vật nuôi hoặc kho đồ chế biến, nhấn **P** hoặc bấm nút ghim để đánh dấu đích trên bản đồ. Lịch ưu tiên ô trồng loại cây đang chọn đã lớn nhất, hoặc ghim ruộng nếu chưa trồng. Ghim không di chuyển nhân vật, giao hàng hay lưu; **N** vẫn bật/tắt chỉ đường.

QA --round43 kiểm 18 quy tắc, 5 thao tác và sáu ảnh ở hai kích thước. --require-r43 kiểm bản ZIP 0.43.0.

## Xem lại trước khi cất đồ giao hàng (0.44)

Nếu cất đồ vào rương sẽ làm thiếu hàng cho một đơn đang đủ, lần bấm đầu chỉ hiện cảnh báo. Xem lại rồi bấm xác nhận lần nữa nếu vẫn muốn cất đúng số đó. Đổi món, số lượng hoặc đóng rương sẽ hủy xác nhận cũ. Cất hàng dư và lấy đồ vẫn một lần bấm; bảng không hủy đơn hay tự lưu.

QA --round44 kiểm 24 quy tắc, 6 thao tác và bốn ảnh cảnh báo/xác nhận ở hai kích thước. --require-r44 kiểm bản ZIP 0.44.0.

## Thử bầu trời trong Photo Studio (0.45)

Mở **O**, nhấn **Y** để đổi giữa thời tiết thật, nắng, nhiều mây, mưa và tuyết lất phất. Bấm **H** để ẩn hoặc hiện hướng dẫn. Mầu trời xem trước không đổi thời tiết, lịch hay giá bán của nông trại. Chỉ thoát xem thử không tạo ảnh.

QA --round45 kiểm 16 quy tắc, 6 thao tác và sáu ảnh so sánh khung cảnh. --require-r45 kiểm bản ZIP 0.45.0.

## Tìm đồ trong túi (0.46)

Mở túi bằng **I** hoặc **Y**, rồi nhấn **F**, **LB+X** hoặc bấm nút **Tìm/Find**. Nhập tên tiếng Anh hoặc tiếng Việt có dấu hay không dấu, ví dụ `lua mi`. Bấm một kết quả để chọn; nhấn **Enter/A** hoặc bấm **Hiện trong túi/Show in Bag** để về đúng dòng trong túi mà không trang bị. **Esc/B** quay lại túi. Đồ chỉ nằm trong rương không xuất hiện.

QA --round46 kiểm 24 quy tắc tìm, 6 thao tác và sáu ảnh ở 720p/960x600. --require-r46 kiểm bản ZIP 0.46.0.

## Chữ lớn cho hướng dẫn tiếng Việt (0.47)

Mở hướng dẫn bằng **V**, nhấn **Tab/RB** hoặc bấm nút cỡ chữ để đổi cỡ. Khi dùng chữ lớn, nhấn lên/xuống, cuộn chuột hoặc bấm nút lật trang; trái/phải hoặc bấm tên mục để đổi mục. **V** hoặc **Esc/B** để đóng. Cỡ chữ và trang đang đọc chỉ dùng trong phiên, không ghi vào tiến trình hay tùy chọn.

QA --round47 kiểm 24 quy tắc, 6 thao tác và sáu ảnh; có mẫu chương chật vừa hai trang. --require-r47 kiểm bản ZIP 0.47.0.

## Tổng kết nhật ký theo ngày (0.48)

Nhấn **L** (tay cầm: **Back/Select**) để mở Nhật ký, rồi nhấn **T/RB** hoặc bấm **Tổng kết/Summary**. Dùng phím trái/phải, **D-pad** hoặc bấm chuột vào **Hôm nay/Hôm qua** để chọn ngày; **Hôm qua** chỉ dùng được từ ngày 2. Nhấn **T/RB**, **Esc/B** hoặc bấm nút **X** để quay lại danh sách nhật ký với bộ lọc đang dùng.

Bảng chỉ cộng các mục của ngày đã chọn còn trong nhật ký phiên này: tiền thu/chi, thay đổi trong túi, lượt qua cổng, nghỉ và thay đổi cấp hoặc mùa. Với rương, sổ chỉ ghi thay đổi trong túi khi thực sự cất hoặc lấy đồ; xem trước hay hủy không tạo mục. Khi nhật ký ghi đè mục cũ, số liệu có thể không đầy đủ. Không có mục ghi nhận không có nghĩa là nông trại không hoạt động. Xem bảng không đổi giờ, đồ trong túi hay bản lưu.

## Nút đóng dùng chung / Close buttons (0.49)

Bấm **X** ở góc trên bên phải để đóng bảng tra cứu phím, lịch gieo, chăm sóc vật nuôi, hướng dẫn **V** hoặc một trong hai bảng **F12**. Trong bảng xem giá, **X** chỉ quay lại quầy Harvest Market. Bấm chỗ khác không đóng các bảng này; các phím tắt cũ vẫn dùng được.

Click the top-right **X** to close Controls, Planting Calendar, Animal Care, the **V** guide, or either **F12** view. In Market Outlook, **X** returns to the Market. Clicking elsewhere does not dismiss these panels; existing shortcuts still work.

## Thay đổi nội bộ khi vẽ / Rendering internals (0.50)

Game dùng chung kết quả tìm mục tiêu dưới con trỏ trong mỗi khung hình và tính vị trí vẽ vật nuôi trong một lượt, không đổi trạng thái của chúng. Sáu cảnh đã được đối chiếu ở 960×600 và 1280×720: ảnh trước và sau khớp từng điểm ảnh. Bạn không cần đổi cài đặt; thay đổi này không cam kết một mức tăng FPS.

The renderer shares one pointer-pick result per frame and computes animal draw positions in one pass without changing animal state. Six scenes produced identical before-and-after pixels at 960×600 and 1280×720. No setting changes are needed, and no specific FPS gain is claimed.

### Playtest nhanh và danh sách thử tay

Tạo bản chạy riêng (không mở game), rồi lấy đường dẫn từ dòng `QA_EXECUTABLE=`:

```powershell
python tools/qa.py --build-only --timeout 100
python tools/qa.py --focused playtest-smoke --focused-graphics --exe "<đường dẫn QA_EXECUTABLE>" --playtest-budget 90
```

Lệnh thứ hai mở các ca thử tự động ở 960×600 và chỉ dùng hồ sơ do QA tạo dưới `qa-results`. Kết quả nằm trong `playtest-smoke/playtest-report.json`, gồm từng chặng, thời gian, ảnh kiểm tra và mã SHA-256 của bản chạy. Bàn phím được phát lại bằng Raylib, tay cầm được mô phỏng. Bản báo cáo này không thay cho thử tay hoặc QA phát hành. Đừng chạy với dữ liệu nông trại thật.

Khi có người thử trực tiếp, hãy dùng một thư mục riêng với hồ sơ thử, rồi đánh dấu đạt hoặc ghi lại lỗi cho từng mục sau:

- Bàn phím: đi từ nhà ra ruộng, gieo và thu hoạch; dùng Shift, xem số lượng mới rồi nhấn Enter bán đúng lô, Esc đóng chợ, rồi về nhà.
- Tay cầm thật: rút tay cầm khi đang giữ nút xác nhận ở Chợ; kết nối lại, thả rồi nhấn mới. Không được bán thêm trước lần nhấn mới.
- Mất tiêu điểm: chuyển sang cửa sổ khác, quay lại và tiếp tục. Nút tiếp tục không được đồng thời thực hiện thao tác trong game.
- Giao diện 960×600: kiểm tra Chợ, HUD và bộ chọn hồ sơ bằng tiếng Anh và tiếng Việt với tương phản cao.
- Hồ sơ: lưu một thay đổi ở hồ sơ thử có tên, đóng và mở lại. Tiến trình của Main phải giữ nguyên.

Giữ trạng thái **chưa thử tay** cho mục chưa được kiểm tra trực tiếp. Xem ảnh không đồng nghĩa với đã thử thao tác.

### Kiểm tra chứng cứ trước khi đóng gói

- `python tools/release_provenance.py audit --commit <SHA-đầy-đủ>` chỉ xem tên tệp trong commit và index. Lặp lại `--expect-path <tệp>` để kiểm đúng phạm vi thay đổi đã chọn. Tệp tiến trình cũ đã được theo dõi (nếu có) chỉ được ghi nhận, không đọc nội dung hay tự xóa.
- `python tools/release_provenance.py export --commit <SHA-đầy-đủ> --to <thư-mục-mới-bên-ngoài-repo>` tạo bản mã nguồn đúng commit cùng fixture migration cố định. Không gồm save, tùy chọn, hồ sơ, ảnh, bản chạy cũ hay kết quả QA trước.
- Để kiểm tra report mà chưa tạo ZIP, dùng `python tools/package.py <report.json> --verify-only --require-r50 --expect-commit <SHA-đầy-đủ>`. Nếu QA chạy trong bản export không có Git, thêm `--source-repo <repo-Git-cục-bộ>` để đối chiếu. Cần báo cáo đồ họa đầy đủ; kết quả headless, build-only và playtest không đủ điều kiện.
- `python tools/package.py --inspect-stage <ZIP-đã-stage>` đối chiếu ZIP, manifest và report gốc mà không ghi lại, sửa hay xóa tệp. Khi đóng gói với `--expect-commit` phải ghi manifest; gói stage không phải bản đã phát hành.
