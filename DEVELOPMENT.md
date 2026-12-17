# Cozy Hollow Farm: nhật ký phát triển

## Phạm vi

Bản Odin + raylib chạy trên Windows, không dùng file đồ họa ngoài. Tài liệu gốc yêu cầu Farm, Shop Town, kinh tế khép kín, 4 cấp mở rộng, 4 mùa và JSON. Hướng dẫn chạy nằm trong README.md.

Mốc đầu tiên: build khung đã đạt. Các phần cây trồng/vật nuôi và lưu/tải đã qua kiểm thử riêng. Chưa coi là baseline hoàn tất cho đến khi cùng một bản build qua tự kiểm thử, kiểm tra lưu qua hai tiến trình, và ảnh Farm/Town ở 720p/1080p.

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
