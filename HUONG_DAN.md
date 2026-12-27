# Quantum ESPRESSO 7.6 cho Windows

Bản vá và script để build [Quantum ESPRESSO](https://www.quantum-espresso.org)
thành **chương trình Windows 64-bit gốc**, từ source chính thức, kèm các
plugin, Environ và ELPA. Gói đã build chạy trên Windows 10/11, không cần WSL,
Cygwin hay MSYS2.

English: [README.md](README.md)

QE chính thức chỉ hỗ trợ Linux/Unix và macOS. Source có sẵn một số nhánh
`_WIN32`, nhưng với gfortran chúng không được bật và một phần không còn biên
dịch được. Các bản vá ở đây sửa những chỗ đó, làm cho đa luồng OpenMP của QE
có ích trên Windows, và sửa lỗi của QE 7.6, của các plugin và của Environ mà
các bài test phát hiện; phần còn lại là source nguyên gốc, build bằng bộ công
cụ MSYS2 UCRT64 (gfortran, OpenBLAS, FFTW3, libxc, HDF5, và Microsoft MPI +
ScaLAPACK cho bản MPI).

Đây không phải bản phát hành chính thức của Quantum ESPRESSO. Lỗi của các bản
build này xin báo [tại đây](https://github.com/anvu523/QE-for-window/issues),
đừng báo cho nhóm phát triển QE trước khi tái hiện được trên hệ được hỗ trợ.

## Có những gì

| | |
|---|---|
| Chương trình | 126: toàn bộ chương trình của QE (`pw.x`, `ph.x`, `pp.x`, `cp.x`, `neb.x`, `hp.x`, `epw.x`, `turbo_*.x`, `kcw.x`, `xspectra.x`, `pwcond.x`, `ld1.x`, `wannier90.x`, ...), có OS-CDFT (`pw.x -oscdft`, `oscdft_*.x`) |
| Plugin | GIPAW (`gipaw.x`: tham số NMR và EPR), D3Q (`d3q.x`, `d3_*.x`: hằng số lực bậc ba, độ rộng vạch phonon, độ dẫn nhiệt), `pw2qmcpack.x` |
| Environ 3.1.1 | dung môi ẩn và các môi trường bao quanh khác: `pw.x --environ` |
| `QE-7.6-win64` | đa luồng OpenMP. Không cần cài thêm gì. |
| `QE-7.6-win64-mpi` | MPI + OpenMP, ScaLAPACK và ELPA. Cần cài [Microsoft MPI](https://learn.microsoft.com/message-passing-interface/microsoft-mpi). |
| Thư viện | OpenBLAS, FFTW3, libxc 7, HDF5, FoX; ELPA 2026.02.002 ở bản MPI |
| Dữ liệu lưu | hàm sóng và mật độ điện tích là file HDF5 (`.hdf5`) |
| Giao diện socket i-PI | có (`pw.x --ipi host:cổng`) |
| Tài liệu | thư mục `Doc`: mô tả input của từng chương trình (`INPUT_PW.html`, ...), sách hướng dẫn của GIPAW và D3Q |
| Không có | bản GPU (mã GPU của QE cần trình biên dịch Fortran của NVIDIA, chỉ có cho Linux); PWgui (chương trình Tcl cần các gói Itk và Iwidgets); sách hướng dẫn dạng PDF |

Mỗi thay đổi đều được GitHub Actions build và test lại cho cả hai bản, gói
được giữ làm artifact của lần chạy. Đẩy một tag `v...` sẽ phát hành gói của
lần chạy mới nhất đó ở trang
[Releases](https://github.com/anvu523/QE-for-window/releases); không build lại
khi phát hành.

## Dùng gói đã build

Giải nén vào đâu cũng được rồi thêm thư mục `bin` vào `PATH`. Trong PowerShell:

```powershell
$env:PATH = "C:\duong\dan\QE-7.6-win64\bin;" + $env:PATH
cmd /c "pw.x -in si.scf.in > si.scf.out"
```

Bản MPI (cài runtime một lần bằng `winget install -e --id Microsoft.msmpi`):

```powershell
cmd /c "mpiexec -n 4 pw.x -in si.scf.in > si.scf.out"
```

- Dùng `-in` để chỉ file input. Trong Windows PowerShell, dấu `>` ghi file
  dạng UTF-16 mà nhiều công cụ đọc output QE không hiểu; gọi qua `cmd /c` như
  trên thì file là văn bản thường.
- Số luồng: nếu không đặt `OMP_NUM_THREADS`, bản OpenMP dùng mỗi nhân vật lý
  một luồng, bản MPI dùng mỗi tiến trình một luồng. Đặt biến này để chọn số
  khác (`$env:OMP_NUM_THREADS = 4`). Đa luồng làm hệ lớn chạy nhanh hơn; hệ
  nhỏ thì một luồng cũng nhanh như vậy. Xem [Đa luồng OpenMP](#đa-luồng-openmp).
- Số tiến trình MPI (nhân với số luồng) không nên vượt số nhân vật lý.
  Microsoft MPI để tiến trình đang chờ vẫn chiếm CPU, nên chạy quá số nhân sẽ
  chậm đi rất nhiều.
- Thư mục cha của `outdir` phải có sẵn, giống như trên Linux.
- Hàm sóng và mật độ điện tích là file HDF5. File `.dat` của một bản QE build
  không có HDF5 (các gói v7.6 và v7.6.1 là như vậy) không đọc được: hãy chạy
  lại bước scf.
- Nếu input không có `pseudo_dir` và biến `ESPRESSO_PSEUDO` trống, QE tìm
  pseudopotential trong `%USERPROFILE%\espresso\pseudo`.
- Environ đọc input từ file `environ.in` trong thư mục chạy
  `pw.x --environ`; xem mô tả trong `Doc\INPUT_Environ.html`.
- `bin\pp.py` (script của EPW để gom file phonon) cần Python 3.

## Kết quả kiểm thử

Các bài test đi kèm source, với kết quả tham chiếu và ngưỡng sai số của chính
chúng, được chạy cho cả hai bản: xem [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md).

| QE 7.6 | OpenMP | MPI (2 tiến trình) |
|---|---|---|
| Unit test của QE | 33 / 33 | 45 / 45 |
| Test-suite của QE | 618 / 652 | 646 / 654 |
| Test-suite của Environ | 71 / 71 | 68 / 71 |
| Kiểm tra các plugin | 6 / 6 | 6 / 6 |

Các test lệch so với tham chiếu được ghi kèm lý do trong
[tests/known_deviations.txt](tests/known_deviations.txt); không có test nào
hỏng mà không rõ nguyên nhân. Trong 34 test lệch của bản OpenMP, 28 test là
của bộ giải Boltzmann lặp của EPW, vốn cần MPI.

## Tự build

Cài [MSYS2](https://www.msys2.org), mở cửa sổ **UCRT64**, rồi:

```bash
git clone https://github.com/anvu523/QE-for-window
cd QE-for-window
bash scripts/build_all.sh                  # bản OpenMP
QE_VARIANT=mpi bash scripts/build_all.sh   # bản MPI (cài Microsoft MPI trước)
```

Mỗi bước xong để lại một mốc, chạy lại sẽ tiếp tục từ chỗ dở (`CLEAN=1` để bỏ
các mốc). Mọi thứ được build trong `~/qe-build` (đổi bằng `QE_WORK`); gói nằm
trong `dist/`.

| Bước | Script | Việc |
|---|---|---|
| setup | `1_setup_msys2.sh` | cài trình biên dịch và thư viện bằng `pacman` |
| source | `2_get_source.sh` | tải source chính thức của QE từ GitLab và của ELPA từ trang của ELPA (kiểm SHA-256), các plugin d3q, qe-gipaw và Environ từ kho git của chúng (commit cố định); áp `patches/` |
| build | `3_build.sh` | Environ và ELPA bằng `configure` và `make` của chúng, rồi QE bằng CMake + Ninja; CMake của QE tự tải devxlib, mbd, wannier90, fox và pw2qmcpack đúng commit QE ghi lại |
| test | `4_test.sh` | unit test và test-suite của QE, test-suite của Environ, kiểm tra các plugin (pseudopotential tải từ máy chủ của QE) |
| package | `5_package.sh` | gom chương trình, DLL cần thiết, `Doc` và giấy phép vào một thư mục |
| smoke | `6_smoke_test.sh` | chạy gói khi `PATH` không có thư mục trình biên dịch của MSYS2 |

Biến hữu ích: `JOBS`, `TEST_JOBS`, `MPI_TEST_PROCS`, `TEST_SKIP`, `SKIP_TESTS=1`, `QE_MARCH`
(`native` để tối ưu cho CPU của bạn; mặc định `x86-64-v2` chạy được trên mọi
CPU 64-bit từ khoảng 2009), `QE_TARGETS` (ví dụ `pw ph` để chỉ build vài
chương trình).

## Đa luồng OpenMP

Ở các gói đến v7.6.1, chạy với hơn một luồng lại *chậm hơn* một luồng nhiều
lần: 20 giây thay vì 0,7 giây cho ô silic hai nguyên tử với 12 luồng. Có hai
nguyên nhân cộng lại. QE biến đổi Fourier một hàm sóng theo từng "que"
(stick), và FFTW, khi được cho dùng nhiều luồng, khởi động các luồng cho từng
que một; trong khi đó thư viện OpenMP của gfortran trên Windows mất khoảng 20
đến 50 micro giây để khởi động các luồng của một vùng song song, lâu hơn nhiều
so với phép biến đổi một que. (Trên Linux các luồng đang chờ quay vòng một lúc
giữa hai vùng song song nên chi phí này gần như không lộ ra.)

Bản vá `0016` đưa việc chia việc lên một tầng: các luồng OpenMP của QE tự chia
nhau các que và các mặt phẳng của một phép biến đổi, mỗi luồng chạy các plan
FFTW được lập cho một luồng, và lưới dưới 64000 điểm thì chỉ dùng một luồng.
Bản vá `0017` đặt mặc định là mỗi nhân vật lý một luồng (mặc định của OpenMP,
mỗi bộ xử lý logic một luồng, còn chậm hơn chạy một luồng trên máy có
hyper-threading).

Thời gian chạy `pw.x` tính bằng giây trên máy 6 nhân (Ryzen 5 7535HS), siêu ô
silic:

| Số luồng | 2 nguyên tử | 64 nguyên tử | 216 nguyên tử (2 bước scf) |
|---|---|---|---|
| 1 | 0,59 | 6,4 | 49,6 |
| 2 | 0,63 | 5,1 | |
| 4 | | 4,4 | 27,7 |
| 6 | 0,70 | 5,2 | 27,1 |
| 12 | 0,73 | 8,8 | 31,0 |
| 2, trước bản vá | 8 | 52,7 | |

Năng lượng giống nhau với mọi số luồng.

## Các bản vá

Cho Windows:

| Bản vá | Vấn đề trên Windows | Cách sửa |
|---|---|---|
| `0001-cmake-windows-build` | gfortran không định nghĩa `_WIN32`, nên các nhánh Windows trong mã Fortran (dấu `\`, thiết bị `NUL:`) không được biên dịch | định nghĩa `_WIN32` cho Fortran |
| | stack mặc định 1 MB, trong khi Linux là 8 MB | dành 256 MB lúc link |
| | devxlib dùng `<sys/times.h>` không có trên Windows (và không cần đến) | header rỗng trong `cmake/win32` |
| | lỗi link với ELPA dạng thư viện tĩnh: CMake đặt ScaLAPACK trước ELPA | ghi ScaLAPACK sau ELPA |
| `0002-wall-clock` | nhánh Windows của `cptimer.c` không biên dịch được với gcc mới | viết lại bằng `GetSystemTimePreciseAsFileTime` |
| `0003-files-and-directories` | `copy.c` mở file ở chế độ văn bản: đổi ký tự xuống dòng, dừng ở byte Ctrl-Z | chế độ nhị phân |
| | `stat()` báo "không có" với đường dẫn kết thúc bằng `\` | bỏ dấu phân cách cuối trước khi kiểm tra |
| `0004-memory-report` | báo cáo bộ nhớ luôn bằng 0 | `GlobalMemoryStatusEx`, `GetProcessMemoryInfo` |
| `0005-sockets-winsock` | giao diện i-PI chỉ là hàm rỗng | Winsock2 |
| `0006-default-pseudo-dir` | `HOME` thường không có trên Windows | dùng thêm `USERPROFILE` |
| `0007-epw-shell-commands` | EPW và `pp.py` gọi lệnh Unix (`mkdir -p`, `ls \| grep \| wc`, `cp`, `rm`) | lệnh `cmd.exe` tương đương trong Fortran, hàm xử lý file của Python trong `pp.py` |
| `0013-d3q-command-line` | các công cụ của D3Q (`d3_q2r.x`, `d3_asr3.x`, ...) tìm tham số trong cả dòng lệnh, mà shell của Windows truyền chương trình kèm thư mục: `-o` bị tìm thấy trong `C:\qe-omp\bin\d3_q2r.x.exe` | chỉ phân tích các đối số; tham số phải đứng sau dấu cách |
| `0014-d3q-mpi-module` | D3Q include `mpif.h` bên trong một module; với thư viện Microsoft MPI của MSYS2 thì `MPI_IN_PLACE` không được định nghĩa lúc link | `USE mpi`, như QE |
| `0016-fft-openmp-threads` | hơn một luồng OpenMP làm mọi phép tính chậm đi nhiều lần (xem trên) | các luồng OpenMP chia nhau que và mặt phẳng |
| `0017-default-threads` | mặc định mỗi bộ xử lý logic một luồng | mỗi nhân vật lý một luồng; mỗi tiến trình MPI một luồng |
| `environ/0001-wall-clock` | như `0002`, ở bản sao file đó trong Environ | |
| `elpa/0001-fortran-dependencies` | makefile của ELPA cho phụ thuộc giữa các module Fortran ghi ra `/dev/stdout` và không biết tên chương trình có đuôi `.exe` | ghi thẳng vào pipe; bỏ `$(EXEEXT)` |
| `elpa/0002-windows-c-runtime` | ELPA dùng những thứ thư viện C của Windows không có hoặc khai báo khác: `/proc`, `alloca.h`, `posix_memalign`, kiểu số đếm của `lfind` | dùng cái tương đương của Windows |

Các bản vá này chỉ có hiệu lực trên Windows, trừ chế độ nhị phân trong
`copy.c`, cách phân tích dòng lệnh của `0013` và cách chia luồng của `0016`,
vốn cũng chạy như vậy trên Linux.

Lỗi không liên quan tới Windows, do các bài test phát hiện:

| Bản vá | Lỗi | Cách sửa |
|---|---|---|
| `0008-epw-without-mpi` | EPW build không MPI: `epwread = .true.` bị crash vì `epmatwp` chỉ được cấp phát trong nhánh MPI | cấp phát mảng |
| | EPW build không MPI: `etf_mem = 1` dừng với "error reading file .epmatwp" do file được mở với độ dài bản ghi sai | dùng đúng độ dài bản ghi được đọc |
| `0009-kcw-pioud-fixes` | KCW: hai chuỗi format thiếu dấu phẩy, lỗi lúc chạy với gfortran từ bản 15 | thêm dấu phẩy |
| | PIOUD: ba mảng bị dùng trước khi cấp phát (crash) | chỉ dùng khi đã cấp phát |
| `0010-phonon-effective-charges` | `ph.x`, điện tích hiệu dụng với pseudopotential ultrasoft hoặc PAW: `add_dkmds` đọc mảng có `nbnd_occ` cột như thể có `nbnd` cột (thỉnh thoảng crash khi có dải trống) | dùng đúng số cột của mảng |
| `0011-test-suite-benchmark-links` | CMake dừng ở `test-suite` khi bật OS-CDFT: vòng tìm file tham chiếu của một test kết thúc ở 50, còn điều kiện "không tìm thấy" lại so với 10 | so với 50 |
| `0012-d3q-for-qe-7.6` | commit D3Q mà QE 7.6 ghi lại không biên dịch được với QE 7.6 (`sgam_ph` đã thành `sgam_lr`; `matches` và `imatches` đã chuyển vào module) | sửa năm file dùng chúng (một file nằm trong `0013`) |
| `0015-xml-pseudo-projectors` | QE build với FoX: mọi chương trình đọc `data-file-schema.xml` đều crash, vì danh sách giá trị `l` của pseudopotential được đọc vào một mảng chưa cấp phát; với MPI nó còn được gửi sang các tiến trình cũng chưa có mảng | cấp phát ở cả hai chỗ |
| `0018-d3q-zgemm-arguments` | D3Q truyền số thực cho hàm `ZGEMM` của BLAS ở chỗ cần số phức, nên phần ảo là bất cứ thứ gì nằm kế tiếp trong bộ nhớ: độ rộng vạch phonon của `d3_lw.x` và `d3_tk.x` lớn gấp vài trăm lần giá trị đúng | hằng số phức, như chính D3Q đã sửa về sau |
| `0019-cp-cg-line-search` | `cp.x` với `electron_dynamics = 'cg'`: bước dò theo đường dựng một parabol qua ba giá trị năng lượng. Khi electron đã ở cực tiểu (lần cực tiểu hoá cuối của một lần chạy), ba giá trị chỉ khác nhau cỡ sai số làm tròn; nếu hệ số bậc hai ra đúng bằng 0 thì bước `-b/(2a)` là vô cùng. Hàm sóng, lực và năng lượng thành NaN, và chương trình dừng vì segmentation fault khi ghi file restart (1 trong 82 lần chạy của một test) | parabol như vậy không có cực tiểu: lấy bước thử hoặc nửa bước thử, như chính hàm đó vẫn làm khi hệ số âm |
| `environ/0002-fft-without-mpi` | Environ 3.1.1 build không MPI không chạy được: các phép biến đổi Fourier của nó luôn đi qua bộ FFT song song, mà không có MPI thì bộ này trả về rác, nên `pw.x --environ` dừng vì độ phân cực không hội tụ | bộ mô tả FFT tuần tự khi không có MPI |

Hai việc nữa do script build đặt, không cần bản vá:

- `-std=legacy` cho các file Fortran của QE. Từ bản 15, chương trình biên dịch
  bằng gfortran sẽ dừng khi gặp FORMAT thiếu dấu phẩy giữa hai mục; QE và các
  plugin có khoảng 25 chỗ như vậy ngoài hai chỗ của `0009` (`gipaw.x` đi
  qua một chỗ trong mọi lần chạy). Với tuỳ chọn này chúng được chấp nhận như ở
  các trình biên dịch cũ.
- qe-gipaw lấy ở tag `7.6`: commit mà QE 7.6 ghi lại cho plugin này cũ hơn và
  không biên dịch được với QE 7.6.

Còn một giới hạn của chính QE ở bản OpenMP: bộ giải Boltzmann lặp của EPW
(`iterative_bte`) cần MPI. Hãy dùng bản MPI cho việc đó.
`scripts/dev_make_patches.sh` tạo lại các bản vá từ các cây source đã sửa.

`scripts/testcode_win.py` chạy `testcode.py` gốc của QE bằng Python cho
Windows: nó chuyển các lệnh shell sang bash và thêm một kiểm tra. Test cũng bị
tính là hỏng khi chương trình dừng với thông báo lỗi mà lần chạy tham chiếu
không có, hoặc không chạy tới "JOB DONE" trong khi lần chạy tham chiếu có;
script gốc của QE thì vẫn so những gì lần chạy đó kịp in ra. Dữ liệu tham
chiếu và ngưỡng sai số là của QE và của Environ. `scripts/plugin_tests.sh` so
kết quả chạy các plugin với kết quả tham chiếu đi kèm chúng.

## Giấy phép

Quantum ESPRESSO được phát hành theo GNU General Public License, phiên bản 2
trở lên ([LICENSE](LICENSE)); bản vá và script ở đây theo cùng giấy phép. Các
gói có kèm văn bản giấy phép của các plugin và thư viện bên trong. Nếu dùng
Quantum ESPRESSO trong công trình công bố, hãy trích dẫn theo hướng dẫn tại
<https://www.quantum-espresso.org/quote>.
