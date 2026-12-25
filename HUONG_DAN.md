# Quantum ESPRESSO 7.6 cho Windows

Bản vá và script để build [Quantum ESPRESSO](https://www.quantum-espresso.org)
thành **chương trình Windows 64-bit gốc**, từ source chính thức. Gói đã build
chạy trên Windows 10/11, không cần WSL, Cygwin hay MSYS2.

English: [README.md](README.md)

QE chính thức chỉ hỗ trợ Linux/Unix và macOS. Source có sẵn một số nhánh
`_WIN32`, nhưng với gfortran chúng không được bật và một phần không còn biên
dịch được. Bảy bản vá nhỏ ở đây sửa những chỗ đó, và hai bản vá nữa sửa lỗi
của chính QE 7.6 mà test-suite phát hiện; phần còn lại là source QE 7.6
nguyên gốc, build bằng bộ công cụ MSYS2 UCRT64 (gfortran, OpenBLAS, FFTW3,
libxc, và Microsoft MPI + ScaLAPACK cho bản MPI).

Đây không phải bản phát hành chính thức của Quantum ESPRESSO. Lỗi của các bản
build này xin báo [tại đây](https://github.com/anvu523/QE-for-window/issues),
đừng báo cho nhóm phát triển QE trước khi tái hiện được trên hệ được hỗ trợ.

## Có những gì

| | |
|---|---|
| Chương trình | đủ 107 chương trình của bản build mặc định: `pw.x`, `ph.x`, `pp.x`, `cp.x`, `neb.x`, `hp.x`, `epw.x`, `turbo_*.x`, `kcw.x`, `xspectra.x`, `pwcond.x`, `ld1.x`, `wannier90.x`, `pw2wannier90.x`, ... |
| `QE-7.6-win64` | đa luồng OpenMP. Không cần cài thêm gì. |
| `QE-7.6-win64-mpi` | MPI + OpenMP, ScaLAPACK. Cần cài [Microsoft MPI](https://learn.microsoft.com/message-passing-interface/microsoft-mpi). |
| Thư viện | OpenBLAS, FFTW3, libxc 7 |
| Giao diện socket i-PI | có (`pw.x --ipi host:cổng`) |
| Không có | output HDF5, ELPA, GPU, các plugin tuỳ chọn (Environ, GIPAW, D3Q, ...) |

Mỗi thay đổi đều được GitHub Actions build và test lại cho cả hai bản, gói
được giữ làm artifact của lần chạy. Đẩy một tag `v...` sẽ phát hành gói của
lần chạy mới nhất đó ở trang
[Releases](https://github.com/anvu523/QE-for-window/releases); không build lại
khi phát hành.

## Dùng gói đã build

Giải nén vào đâu cũng được rồi thêm thư mục `bin` vào `PATH`. Trong PowerShell:

```powershell
$env:PATH = "C:\duong\dan\QE-7.6-win64\bin;" + $env:PATH
$env:OMP_NUM_THREADS = 4
cmd /c "pw.x -in si.scf.in > si.scf.out"
```

Bản MPI (cài runtime một lần bằng `winget install -e --id Microsoft.msmpi`):

```powershell
$env:OMP_NUM_THREADS = 1
cmd /c "mpiexec -n 4 pw.x -in si.scf.in > si.scf.out"
```

- Dùng `-in` để chỉ file input. Trong Windows PowerShell, dấu `>` ghi file
  dạng UTF-16 mà nhiều công cụ đọc output QE không hiểu; gọi qua `cmd /c` như
  trên thì file là văn bản thường.
- Số tiến trình MPI (nhân với số luồng) không nên vượt số nhân vật lý.
  Microsoft MPI để tiến trình đang chờ vẫn chiếm CPU, nên chạy quá số nhân sẽ
  chậm đi rất nhiều.
- Thư mục cha của `outdir` phải có sẵn, giống như trên Linux.
- Nếu input không có `pseudo_dir` và biến `ESPRESSO_PSEUDO` trống, QE tìm
  pseudopotential trong `%USERPROFILE%\espresso\pseudo`.
- `bin\pp.py` (script của EPW để gom file phonon) cần Python 3.

## Kết quả kiểm thử

Unit test và test-suite của chính QE, với kết quả tham chiếu và ngưỡng sai số
của QE, được chạy cho cả hai bản: xem [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md).

| QE 7.6 | OpenMP | MPI (2 tiến trình) |
|---|---|---|
| Unit test | 33 / 33 | 45 / 45 |
| Test-suite | 614 / 644 | 642 / 646 |

Vài test lệch so với tham chiếu được ghi kèm lý do trong
[tests/known_deviations.txt](tests/known_deviations.txt).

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
| source | `2_get_source.sh` | tải source chính thức từ GitLab, kiểm SHA-256, áp `patches/` |
| build | `3_build.sh` | CMake + Ninja; CMake của QE tự tải devxlib, mbd, wannier90 đúng commit QE ghi lại |
| test | `4_test.sh` | unit test và test-suite (pseudopotential tải từ máy chủ của QE) |
| package | `5_package.sh` | gom chương trình và DLL cần thiết vào một thư mục |
| smoke | `6_smoke_test.sh` | chạy gói khi `PATH` không có thư mục trình biên dịch của MSYS2 |

Biến hữu ích: `JOBS`, `TEST_JOBS`, `MPI_TEST_PROCS`, `TEST_SKIP`, `SKIP_TESTS=1`, `QE_MARCH`
(`native` để tối ưu cho CPU của bạn; mặc định `x86-64-v2` chạy được trên mọi
CPU 64-bit từ khoảng 2009), `QE_TARGETS` (ví dụ `pw ph` để chỉ build vài
chương trình).

## Các bản vá

| Bản vá | Vấn đề trên Windows | Cách sửa |
|---|---|---|
| `0001-cmake-windows-build` | gfortran không định nghĩa `_WIN32`, nên các nhánh Windows trong mã Fortran (dấu `\`, thiết bị `NUL:`) không được biên dịch | định nghĩa `_WIN32` cho Fortran |
| | stack mặc định 1 MB, trong khi Linux là 8 MB | dành 256 MB lúc link |
| | devxlib dùng `<sys/times.h>` không có trên Windows (và không cần đến) | header rỗng trong `cmake/win32` |
| `0002-wall-clock` | nhánh Windows của `cptimer.c` không biên dịch được với gcc mới | viết lại bằng `GetSystemTimePreciseAsFileTime` |
| `0003-files-and-directories` | `copy.c` mở file ở chế độ văn bản: đổi ký tự xuống dòng, dừng ở byte Ctrl-Z | chế độ nhị phân |
| | `stat()` báo "không có" với đường dẫn kết thúc bằng `\` | bỏ dấu phân cách cuối trước khi kiểm tra |
| `0004-memory-report` | báo cáo bộ nhớ luôn bằng 0 | `GlobalMemoryStatusEx`, `GetProcessMemoryInfo` |
| `0005-sockets-winsock` | giao diện i-PI chỉ là hàm rỗng | Winsock2 |
| `0006-default-pseudo-dir` | `HOME` thường không có trên Windows | dùng thêm `USERPROFILE` |
| `0007-epw-shell-commands` | EPW và `pp.py` gọi lệnh Unix (`mkdir -p`, `ls \| grep \| wc`, `cp`, `rm`) | lệnh `cmd.exe` tương đương trong Fortran, hàm xử lý file của Python trong `pp.py` |

Các bản vá 0001 đến 0007 chỉ có hiệu lực trên Windows, trừ chế độ nhị phân
trong `copy.c`, vốn không khác gì trên Linux.

Ba bản vá nữa sửa lỗi của QE 7.6 không liên quan tới Windows; test-suite đã
phát hiện chúng (lỗi thứ nhất chỉ lộ ra khi build không có MPI, lỗi thứ hai
với gfortran mới, lỗi thứ ba thỉnh thoảng mới xảy ra, tuỳ vùng nhớ nằm sau
một mảng):

| Bản vá | Lỗi trong QE 7.6 | Cách sửa |
|---|---|---|
| `0008-epw-without-mpi` | EPW build không MPI: `epwread = .true.` bị crash vì `epmatwp` chỉ được cấp phát trong nhánh MPI | cấp phát mảng |
| | EPW build không MPI: `etf_mem = 1` dừng với "error reading file .epmatwp" do file được mở với độ dài bản ghi sai | dùng đúng độ dài bản ghi được đọc |
| `0009-kcw-pioud-fixes` | KCW: hai chuỗi format thiếu dấu phẩy, lỗi lúc chạy với gfortran 16 | thêm dấu phẩy |
| | PIOUD: ba mảng bị dùng trước khi cấp phát (crash) | chỉ dùng khi đã cấp phát |
| `0010-phonon-effective-charges` | `ph.x`, điện tích hiệu dụng với pseudopotential ultrasoft hoặc PAW: `add_dkmds` đọc mảng có `nbnd_occ` cột như thể có `nbnd` cột (thỉnh thoảng crash khi có dải trống) | dùng đúng số cột của mảng |

Còn một giới hạn của chính QE ở bản OpenMP: bộ giải Boltzmann lặp của EPW
(`iterative_bte`) cần MPI. Hãy dùng bản MPI cho việc đó. `scripts/dev_make_patches.sh` tạo lại các bản vá
từ cây source đã sửa.

`scripts/testcode_win.py` chạy `testcode.py` gốc của QE bằng Python cho
Windows: nó chỉ chuyển các lệnh shell sang bash, còn dữ liệu tham chiếu và
ngưỡng sai số là của QE.

## Giấy phép

Quantum ESPRESSO được phát hành theo GNU General Public License, phiên bản 2
trở lên ([LICENSE](LICENSE)); bản vá và script ở đây theo cùng giấy phép. Nếu
dùng Quantum ESPRESSO trong công trình công bố, hãy trích dẫn theo hướng dẫn
tại <https://www.quantum-espresso.org/quote>.
