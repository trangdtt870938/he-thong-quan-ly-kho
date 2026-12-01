/* =====================================================================
   HỆ THỐNG QUẢN LÝ KHO HÀNG – VINAMILK
   CSDL: SQL Server (T-SQL)  |  Tên CSDL: VinamilkWMS
   Gồm: tạo bảng + ràng buộc, chỉ mục, trigger cập nhật tồn kho,
        view báo cáo, dữ liệu mẫu (minh họa).
   Chạy toàn bộ script trong SSMS (các lệnh GO chia batch).
   ===================================================================== */

IF DB_ID(N'VinamilkWMS') IS NULL
    CREATE DATABASE VinamilkWMS;
GO
USE VinamilkWMS;
GO

/* ---------- 0. Xóa bảng cũ (chạy lại nhiều lần) ---------- */
DROP TABLE IF EXISTS CHI_TIET_PHIEU_XUAT;
DROP TABLE IF EXISTS CHI_TIET_PHIEU_NHAP;
DROP TABLE IF EXISTS PHIEU_XUAT;
DROP TABLE IF EXISTS PHIEU_NHAP;
DROP TABLE IF EXISTS TON_KHO;
DROP TABLE IF EXISTS SAN_PHAM;
DROP TABLE IF EXISTS KHO_HANG;
DROP TABLE IF EXISTS THU_KHO;
DROP TABLE IF EXISTS QUAN_LY_KHO;
DROP TABLE IF EXISTS NHAN_VIEN_KHO;
GO

/* ---------- 1. NHÂN VIÊN KHO (siêu kiểu) ---------- */
CREATE TABLE NHAN_VIEN_KHO (
    MaNV         VARCHAR(10)   NOT NULL,
    HoTen        NVARCHAR(100) NOT NULL,
    Email        VARCHAR(100)  NOT NULL,
    SoDienThoai  VARCHAR(15)   NULL,
    TenDangNhap  VARCHAR(50)   NOT NULL,
    MatKhau      VARCHAR(255)  NOT NULL,           -- lưu mã băm (hash), không lưu mật khẩu thô
    NamSinh      INT           NULL,
    GioiTinh     BIT           NULL,               -- 1 = Nam, 0 = Nữ
    CONSTRAINT PK_NHAN_VIEN_KHO PRIMARY KEY (MaNV),
    CONSTRAINT UQ_NVK_Email       UNIQUE (Email),
    CONSTRAINT UQ_NVK_TenDangNhap UNIQUE (TenDangNhap),
    CONSTRAINT CK_NVK_NamSinh CHECK (NamSinh IS NULL OR NamSinh BETWEEN 1900 AND 2100),
    CONSTRAINT CK_NVK_SDT     CHECK (SoDienThoai IS NULL OR SoDienThoai NOT LIKE '%[^0-9+]%')
);
GO

/* ---------- 2. THỦ KHO (kiểu con, PK = FK) ---------- */
CREATE TABLE THU_KHO (
    MaNV            VARCHAR(10)   NOT NULL,
    KhuVucPhuTrach  NVARCHAR(100) NULL,
    NgayNhanChuc    DATE          NULL,
    CONSTRAINT PK_THU_KHO PRIMARY KEY (MaNV),
    CONSTRAINT FK_THU_KHO_NVK FOREIGN KEY (MaNV)
        REFERENCES NHAN_VIEN_KHO(MaNV) ON DELETE CASCADE
);
GO

/* ---------- 3. QUẢN LÝ KHO (kiểu con) ---------- */
CREATE TABLE QUAN_LY_KHO (
    MaQL    VARCHAR(10)   NOT NULL,
    MaNV    VARCHAR(10)   NOT NULL,
    CapBac  NVARCHAR(50)  NULL,
    CONSTRAINT PK_QUAN_LY_KHO PRIMARY KEY (MaQL),
    CONSTRAINT UQ_QLK_MaNV UNIQUE (MaNV),           -- 1 nhân viên chỉ là 1 quản lý
    CONSTRAINT FK_QLK_NVK FOREIGN KEY (MaNV)
        REFERENCES NHAN_VIEN_KHO(MaNV) ON DELETE CASCADE
);
GO

/* ---------- 4. KHO HÀNG ---------- */
CREATE TABLE KHO_HANG (
    MaKho         VARCHAR(10)   NOT NULL,
    TenKho        NVARCHAR(100) NOT NULL,
    ViTri         NVARCHAR(200) NULL,
    SucChuaToiDa  INT           NOT NULL,           -- tính theo đơn vị lưu kho (thùng/lốc/hộp...)
TrangThai     VARCHAR(20)   NOT NULL CONSTRAINT DF_KHO_TrangThai DEFAULT 'HOAT_DONG',
    MaQL          VARCHAR(10)   NOT NULL,
    CONSTRAINT PK_KHO_HANG PRIMARY KEY (MaKho),
    CONSTRAINT CK_KHO_SucChua   CHECK (SucChuaToiDa > 0),
    CONSTRAINT CK_KHO_TrangThai CHECK (TrangThai IN ('HOAT_DONG','BAO_TRI','NGUNG')),
    CONSTRAINT FK_KHO_QL FOREIGN KEY (MaQL) REFERENCES QUAN_LY_KHO(MaQL)
);
GO

/* ---------- 5. SẢN PHẨM ---------- */
CREATE TABLE SAN_PHAM (
    MaSP            VARCHAR(10)   NOT NULL,
    TenSP           NVARCHAR(150) NOT NULL,
    LoaiMatHang     NVARCHAR(50)  NOT NULL,         -- Sữa nước, Sữa chua, Sữa bột, Sữa đặc, Kem...
    DonViTinh       NVARCHAR(20)  NOT NULL,         -- Thùng, Lốc, Hộp, Lon...
    MucTonToiThieu  INT           NOT NULL CONSTRAINT DF_SP_MucTon DEFAULT 0,
    TrangThai       VARCHAR(20)   NOT NULL CONSTRAINT DF_SP_TrangThai DEFAULT 'DANG_KINH_DOANH',
    CONSTRAINT PK_SAN_PHAM PRIMARY KEY (MaSP),
    CONSTRAINT CK_SP_MucTon     CHECK (MucTonToiThieu >= 0),
    CONSTRAINT CK_SP_TrangThai  CHECK (TrangThai IN ('DANG_KINH_DOANH','NGUNG_SU_DUNG'))
);
GO

/* ---------- 6. TỒN KHO (quan hệ CHỨA: KHO_HANG N–N SAN_PHAM) ---------- */
CREATE TABLE TON_KHO (
    MaKho       VARCHAR(10)  NOT NULL,
    MaSP        VARCHAR(10)  NOT NULL,
    SoLuongTon  INT          NOT NULL CONSTRAINT DF_TK_SoLuong DEFAULT 0,
    ViTriKe     NVARCHAR(50) NULL,
    CONSTRAINT PK_TON_KHO PRIMARY KEY (MaKho, MaSP),
    CONSTRAINT CK_TK_SoLuong CHECK (SoLuongTon >= 0),
    CONSTRAINT FK_TK_KHO FOREIGN KEY (MaKho) REFERENCES KHO_HANG(MaKho),
    CONSTRAINT FK_TK_SP  FOREIGN KEY (MaSP)  REFERENCES SAN_PHAM(MaSP)
);
GO

/* ---------- 7. PHIẾU NHẬP ---------- */
CREATE TABLE PHIEU_NHAP (
    MaPhieuNhap  VARCHAR(12) NOT NULL,
    NgayNhap     DATE        NOT NULL CONSTRAINT DF_PN_Ngay DEFAULT (CAST(GETDATE() AS DATE)),
    TrangThai    VARCHAR(20) NOT NULL CONSTRAINT DF_PN_TrangThai DEFAULT 'CHO_DUYET',
    MaKho        VARCHAR(10) NOT NULL,
    MaNV_Lap     VARCHAR(10) NOT NULL,
    MaQL_Duyet   VARCHAR(10) NULL,
    CONSTRAINT PK_PHIEU_NHAP PRIMARY KEY (MaPhieuNhap),
    CONSTRAINT CK_PN_TrangThai CHECK (TrangThai IN ('CHO_DUYET','DA_DUYET','TU_CHOI','HUY')),
    CONSTRAINT CK_PN_Duyet     CHECK (TrangThai <> 'DA_DUYET' OR MaQL_Duyet IS NOT NULL),
    CONSTRAINT FK_PN_KHO FOREIGN KEY (MaKho)      REFERENCES KHO_HANG(MaKho),
    CONSTRAINT FK_PN_NV  FOREIGN KEY (MaNV_Lap)   REFERENCES NHAN_VIEN_KHO(MaNV),
    CONSTRAINT FK_PN_QL  FOREIGN KEY (MaQL_Duyet) REFERENCES QUAN_LY_KHO(MaQL)
);
GO

/* ---------- 8. CHI TIẾT PHIẾU NHẬP ---------- */
CREATE TABLE CHI_TIET_PHIEU_NHAP (
    MaPhieuNhap        VARCHAR(12)  NOT NULL,
    MaSP               VARCHAR(10)  NOT NULL,
    SoLuongNhap        INT          NOT NULL,
    ViTriLuuTruDuKien  NVARCHAR(50) NULL,
    SoLo               VARCHAR(30)  NULL,           -- số lô sản xuất
NgaySanXuat        DATE         NULL,
    HanSuDung          DATE         NULL,
    CONSTRAINT PK_CTPN PRIMARY KEY (MaPhieuNhap, MaSP),
    CONSTRAINT CK_CTPN_SoLuong CHECK (SoLuongNhap > 0),
    CONSTRAINT CK_CTPN_HSD     CHECK (HanSuDung IS NULL OR NgaySanXuat IS NULL OR HanSuDung > NgaySanXuat),
    CONSTRAINT FK_CTPN_PN FOREIGN KEY (MaPhieuNhap) REFERENCES PHIEU_NHAP(MaPhieuNhap) ON DELETE CASCADE,
    CONSTRAINT FK_CTPN_SP FOREIGN KEY (MaSP)        REFERENCES SAN_PHAM(MaSP)
);
GO

/* ---------- 9. PHIẾU XUẤT ---------- */
CREATE TABLE PHIEU_XUAT (
    MaPhieuXuat  VARCHAR(12)   NOT NULL,
    NgayXuat     DATE          NOT NULL CONSTRAINT DF_PX_Ngay DEFAULT (CAST(GETDATE() AS DATE)),
    NoiNhan      NVARCHAR(200) NOT NULL,            -- đại lý / siêu thị / chi nhánh nhận hàng
    LyDo         NVARCHAR(200) NULL,
    TrangThai    VARCHAR(20)   NOT NULL CONSTRAINT DF_PX_TrangThai DEFAULT 'CHO_DUYET',
    MaKho        VARCHAR(10)   NOT NULL,
    MaNV_Lap     VARCHAR(10)   NOT NULL,
    MaQL_Duyet   VARCHAR(10)   NULL,
    CONSTRAINT PK_PHIEU_XUAT PRIMARY KEY (MaPhieuXuat),
    CONSTRAINT CK_PX_TrangThai CHECK (TrangThai IN ('CHO_DUYET','DA_DUYET','TU_CHOI','HUY')),
    CONSTRAINT CK_PX_Duyet     CHECK (TrangThai <> 'DA_DUYET' OR MaQL_Duyet IS NOT NULL),
    CONSTRAINT FK_PX_KHO FOREIGN KEY (MaKho)      REFERENCES KHO_HANG(MaKho),
    CONSTRAINT FK_PX_NV  FOREIGN KEY (MaNV_Lap)   REFERENCES NHAN_VIEN_KHO(MaNV),
    CONSTRAINT FK_PX_QL  FOREIGN KEY (MaQL_Duyet) REFERENCES QUAN_LY_KHO(MaQL)
);
GO

/* ---------- 10. CHI TIẾT PHIẾU XUẤT ---------- */
CREATE TABLE CHI_TIET_PHIEU_XUAT (
    MaPhieuXuat   VARCHAR(12)  NOT NULL,
    MaSP          VARCHAR(10)  NOT NULL,
    SoLuongXuat   INT          NOT NULL,
    ViTriLayHang  NVARCHAR(50) NULL,
    CONSTRAINT PK_CTPX PRIMARY KEY (MaPhieuXuat, MaSP),
    CONSTRAINT CK_CTPX_SoLuong CHECK (SoLuongXuat > 0),
    CONSTRAINT FK_CTPX_PX FOREIGN KEY (MaPhieuXuat) REFERENCES PHIEU_XUAT(MaPhieuXuat) ON DELETE CASCADE,
    CONSTRAINT FK_CTPX_SP FOREIGN KEY (MaSP)        REFERENCES SAN_PHAM(MaSP)
);
GO

/* ---------- 11. Chỉ mục cho khóa ngoại / truy vấn thường dùng ---------- */
CREATE INDEX IX_KHO_MaQL        ON KHO_HANG(MaQL);
CREATE INDEX IX_TK_MaSP         ON TON_KHO(MaSP);
CREATE INDEX IX_PN_MaKho        ON PHIEU_NHAP(MaKho, NgayNhap);
CREATE INDEX IX_PN_MaNV_Lap     ON PHIEU_NHAP(MaNV_Lap);
CREATE INDEX IX_PN_MaQL_Duyet   ON PHIEU_NHAP(MaQL_Duyet);
CREATE INDEX IX_CTPN_MaSP       ON CHI_TIET_PHIEU_NHAP(MaSP);
CREATE INDEX IX_CTPN_HanSuDung  ON CHI_TIET_PHIEU_NHAP(HanSuDung);
CREATE INDEX IX_PX_MaKho        ON PHIEU_XUAT(MaKho, NgayXuat);
CREATE INDEX IX_PX_MaNV_Lap     ON PHIEU_XUAT(MaNV_Lap);
CREATE INDEX IX_PX_MaQL_Duyet   ON PHIEU_XUAT(MaQL_Duyet);
CREATE INDEX IX_CTPX_MaSP       ON CHI_TIET_PHIEU_XUAT(MaSP);
GO

/* =====================================================================
TRIGGER: tự động cập nhật TON_KHO khi phiếu chuyển sang DA_DUYET
   ===================================================================== */

/* --- Phiếu nhập: kiểm tra sức chứa, sau đó cộng tồn --- */
CREATE OR ALTER TRIGGER trg_PhieuNhap_Duyet
ON PHIEU_NHAP
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(TrangThai) RETURN;

    -- Các phiếu vừa chuyển sang DA_DUYET
    DECLARE @Duyet TABLE (MaPhieuNhap VARCHAR(12) PRIMARY KEY, MaKho VARCHAR(10));
    INSERT INTO @Duyet (MaPhieuNhap, MaKho)
    SELECT i.MaPhieuNhap, i.MaKho
    FROM inserted i
    JOIN deleted  d ON d.MaPhieuNhap = i.MaPhieuNhap
    WHERE i.TrangThai = 'DA_DUYET' AND d.TrangThai <> 'DA_DUYET';

    IF NOT EXISTS (SELECT 1 FROM @Duyet) RETURN;

    -- Kiểm tra sức chứa tối đa của kho
    IF EXISTS (
        SELECT 1
        FROM @Duyet x
        JOIN KHO_HANG k ON k.MaKho = x.MaKho
        WHERE ISNULL((SELECT SUM(t.SoLuongTon) FROM TON_KHO t WHERE t.MaKho = x.MaKho), 0)
            + ISNULL((SELECT SUM(ct.SoLuongNhap) FROM CHI_TIET_PHIEU_NHAP ct
                      WHERE ct.MaPhieuNhap = x.MaPhieuNhap), 0) > k.SucChuaToiDa
    )
    BEGIN
        RAISERROR(N'Không thể duyệt: vượt quá sức chứa tối đa của kho.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- Cộng tồn (thêm dòng mới nếu kho chưa có sản phẩm này)
    MERGE TON_KHO AS t
    USING (
        SELECT x.MaKho, ct.MaSP,
               SUM(ct.SoLuongNhap)        AS SoLuong,
               MAX(ct.ViTriLuuTruDuKien)  AS ViTri
        FROM @Duyet x
        JOIN CHI_TIET_PHIEU_NHAP ct ON ct.MaPhieuNhap = x.MaPhieuNhap
        GROUP BY x.MaKho, ct.MaSP
    ) AS s
    ON t.MaKho = s.MaKho AND t.MaSP = s.MaSP
    WHEN MATCHED THEN
        UPDATE SET t.SoLuongTon = t.SoLuongTon + s.SoLuong,
                   t.ViTriKe    = ISNULL(s.ViTri, t.ViTriKe)
    WHEN NOT MATCHED THEN
        INSERT (MaKho, MaSP, SoLuongTon, ViTriKe)
        VALUES (s.MaKho, s.MaSP, s.SoLuong, s.ViTri);
END;
GO

/* --- Phiếu xuất: kiểm tra tồn khả dụng, sau đó trừ tồn --- */
CREATE OR ALTER TRIGGER trg_PhieuXuat_Duyet
ON PHIEU_XUAT
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(TrangThai) RETURN;

    DECLARE @Duyet TABLE (MaPhieuXuat VARCHAR(12) PRIMARY KEY, MaKho VARCHAR(10));
    INSERT INTO @Duyet (MaPhieuXuat, MaKho)
    SELECT i.MaPhieuXuat, i.MaKho
    FROM inserted i
    JOIN deleted  d ON d.MaPhieuXuat = i.MaPhieuXuat
    WHERE i.TrangThai = 'DA_DUYET' AND d.TrangThai <> 'DA_DUYET';

    IF NOT EXISTS (SELECT 1 FROM @Duyet) RETURN;

    -- Kiểm tra tồn khả dụng
    IF EXISTS (
        SELECT 1
        FROM @Duyet x
        JOIN CHI_TIET_PHIEU_XUAT ct ON ct.MaPhieuXuat = x.MaPhieuXuat
        LEFT JOIN TON_KHO t ON t.MaKho = x.MaKho AND t.MaSP = ct.MaSP
        WHERE ISNULL(t.SoLuongTon, 0) < ct.SoLuongXuat
    )
    BEGIN
RAISERROR(N'Không thể duyệt: số lượng xuất vượt quá tồn kho hiện có.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END;

    -- Trừ tồn
    UPDATE t
    SET t.SoLuongTon = t.SoLuongTon - s.SoLuong
    FROM TON_KHO t
    JOIN (
        SELECT x.MaKho, ct.MaSP, SUM(ct.SoLuongXuat) AS SoLuong
        FROM @Duyet x
        JOIN CHI_TIET_PHIEU_XUAT ct ON ct.MaPhieuXuat = x.MaPhieuXuat
        GROUP BY x.MaKho, ct.MaSP
    ) s ON s.MaKho = t.MaKho AND s.MaSP = t.MaSP;
END;
GO

/* =====================================================================
   VIEW BÁO CÁO
   ===================================================================== */

-- Tồn kho chi tiết theo kho + sản phẩm
CREATE OR ALTER VIEW vw_TonKhoChiTiet AS
SELECT k.MaKho, k.TenKho, sp.MaSP, sp.TenSP, sp.LoaiMatHang, sp.DonViTinh,
       t.SoLuongTon, sp.MucTonToiThieu, t.ViTriKe
FROM TON_KHO t
JOIN KHO_HANG k  ON k.MaKho = t.MaKho
JOIN SAN_PHAM sp ON sp.MaSP = t.MaSP;
GO

-- Sản phẩm có tổng tồn (mọi kho) thấp hơn mức tồn tối thiểu → cần nhập thêm
CREATE OR ALTER VIEW vw_SanPhamDuoiMucToiThieu AS
SELECT sp.MaSP, sp.TenSP, sp.MucTonToiThieu,
       ISNULL(SUM(t.SoLuongTon), 0) AS TongTon
FROM SAN_PHAM sp
LEFT JOIN TON_KHO t ON t.MaSP = sp.MaSP
WHERE sp.TrangThai = 'DANG_KINH_DOANH'
GROUP BY sp.MaSP, sp.TenSP, sp.MucTonToiThieu
HAVING ISNULL(SUM(t.SoLuongTon), 0) < sp.MucTonToiThieu;
GO

-- Mức sử dụng sức chứa của từng kho
CREATE OR ALTER VIEW vw_SucChuaKho AS
SELECT k.MaKho, k.TenKho, k.SucChuaToiDa,
       ISNULL(SUM(t.SoLuongTon), 0) AS DangLuuKho,
       CAST(100.0 * ISNULL(SUM(t.SoLuongTon), 0) / k.SucChuaToiDa AS DECIMAL(5,2)) AS TyLeSuDungPhanTram
FROM KHO_HANG k
LEFT JOIN TON_KHO t ON t.MaKho = k.MaKho
GROUP BY k.MaKho, k.TenKho, k.SucChuaToiDa;
GO

-- Lô hàng sắp hết hạn (trong 30 ngày tới) từ các phiếu nhập đã duyệt
CREATE OR ALTER VIEW vw_LoHangSapHetHan AS
SELECT pn.MaPhieuNhap, pn.MaKho, sp.MaSP, sp.TenSP, ct.SoLo, ct.SoLuongNhap, ct.HanSuDung,
       DATEDIFF(DAY, CAST(GETDATE() AS DATE), ct.HanSuDung) AS SoNgayConLai
FROM CHI_TIET_PHIEU_NHAP ct
JOIN PHIEU_NHAP pn ON pn.MaPhieuNhap = ct.MaPhieuNhap AND pn.TrangThai = 'DA_DUYET'
JOIN SAN_PHAM sp   ON sp.MaSP = ct.MaSP
WHERE ct.HanSuDung IS NOT NULL
  AND ct.HanSuDung <= DATEADD(DAY, 30, CAST(GETDATE() AS DATE));
GO

/* =====================================================================
   DỮ LIỆU MẪU (minh họa – có thể sửa theo thực tế)
   ===================================================================== */

-- Nhân viên kho (MatKhau là chuỗi băm giả định)
INSERT INTO NHAN_VIEN_KHO (MaNV, HoTen, Email, SoDienThoai, TenDangNhap, MatKhau, NamSinh, GioiTinh) VALUES
('NV001', N'Nguyễn Văn An',   'an.nv@example.com',    '0901000001', 'annv',    'HASH_PLACEHOLDER_01', 1985, 1),
('NV002', N'Trần Thị Bình',   'binh.tt@example.com',  '0901000002', 'binhtt',  'HASH_PLACEHOLDER_02', 1990, 0),
('NV003', N'Lê Quốc Cường',   'cuong.lq@example.com', '0901000003', 'cuonglq', 'HASH_PLACEHOLDER_03', 1988, 1),
('NV004', N'Phạm Thu Dung',   'dung.pt@example.com',  '0901000004', 'dungpt',  'HASH_PLACEHOLDER_04', 1992, 0),
('NV005', N'Hoàng Minh Em',   'em.hm@example.com',    '0901000005', 'emhm',    'HASH_PLACEHOLDER_05', 1995, 1);

INSERT INTO QUAN_LY_KHO (MaQL, MaNV, CapBac) VALUES
('QL001', 'NV001', N'Quản lý kho cấp cao'),
('QL002', 'NV002', N'Quản lý kho');

INSERT INTO THU_KHO (MaNV, KhuVucPhuTrach, NgayNhanChuc) VALUES
('NV003', N'Khu hàng khô – sữa bột, sữa đặc', '2021-03-01'),
('NV004', N'Khu kho lạnh – sữa chua, kem',     '2022-06-15'),
('NV005', N'Khu sữa nước',                     '2023-01-10');

INSERT INTO KHO_HANG (MaKho, TenKho, ViTri, SucChuaToiDa, TrangThai, MaQL) VALUES
('K001', N'Kho thành phẩm Trường Thọ', N'TP. Hồ Chí Minh', 50000, 'HOAT_DONG', 'QL001'),
('K002', N'Kho lạnh Thống Nhất',       N'TP. Hồ Chí Minh', 20000, 'HOAT_DONG', 'QL001'),
('K003', N'Kho khu vực phía Bắc',      N'Bắc Ninh',        30000, 'HOAT_DONG', 'QL002');

INSERT INTO SAN_PHAM (MaSP, TenSP, LoaiMatHang, DonViTinh, MucTonToiThieu, TrangThai) VALUES
('SP001', N'Sữa tươi tiệt trùng Vinamilk 100% có đường 180ml',  N'Sữa nước', N'Thùng', 1000, 'DANG_KINH_DOANH'),
('SP002', N'Sữa tươi tiệt trùng Vinamilk 100% không đường 1L',   N'Sữa nước', N'Thùng',  800, 'DANG_KINH_DOANH'),
('SP003', N'Sữa chua ăn Vinamilk có đường (lốc 4 hộp)',          N'Sữa chua', N'Lốc',   1500, 'DANG_KINH_DOANH'),
('SP004', N'Sữa chua uống Probi 130ml (lốc 5 chai)',             N'Sữa chua', N'Lốc',   1200, 'DANG_KINH_DOANH'),
('SP005', N'Sữa bột Dielac Alpha Gold 4 – 900g',                 N'Sữa bột',  N'Hộp',    500, 'DANG_KINH_DOANH'),
('SP006', N'Sữa đặc Ông Thọ nhãn đỏ 380g',                       N'Sữa đặc',  N'Lon',    700, 'DANG_KINH_DOANH'),
('SP007', N'Sữa hạt Vinamilk Super Nut 180ml',                   N'Sữa hạt',  N'Thùng',  400, 'DANG_KINH_DOANH'),
('SP008', N'Kem Vinamilk hộp 450ml',                             N'Kem',      N'Hộp',    300, 'NGUNG_SU_DUNG');

-- ----- Phiếu nhập mẫu (lập ở trạng thái CHO_DUYET → duyệt để trigger cộng tồn) -----
INSERT INTO PHIEU_NHAP (MaPhieuNhap, NgayNhap, TrangThai, MaKho, MaNV_Lap, MaQL_Duyet) VALUES
('PN2026-0001', '2026-11-02', 'CHO_DUYET', 'K001', 'NV005', NULL),
('PN2026-0002', '2026-11-03', 'CHO_DUYET', 'K002', 'NV004', NULL),
('PN2026-0003', '2026-11-05', 'CHO_DUYET', 'K001', 'NV003', NULL);

INSERT INTO CHI_TIET_PHIEU_NHAP (MaPhieuNhap, MaSP, SoLuongNhap, ViTriLuuTruDuKien, SoLo, NgaySanXuat, HanSuDung) VALUES
('PN2026-0001', 'SP001', 3000, N'A1-01', 'L261101A', '2026-10-28', '2027-04-28'),
('PN2026-0001', 'SP002', 2000, N'A1-02', 'L261101B', '2026-10-29', '2027-04-29'),
('PN2026-0001', 'SP007',  800, N'A1-03', 'L261101C', '2026-10-30', '2027-04-30'),
('PN2026-0002', 'SP003', 2500, N'C1-01', 'L261102A', '2026-11-01', '2026-12-15'),
('PN2026-0002', 'SP004', 2000, N'C1-02', 'L261102B', '2026-11-01', '2026-12-20'),
('PN2026-0003', 'SP005',  900, N'B2-01', 'L261103A', '2026-09-15', '2028-09-15'),
('PN2026-0003', 'SP006', 1500, N'B2-02', 'L261103B', '2026-09-20', '2028-03-20');

-- Quản lý duyệt → trigger tự cộng TON_KHO
UPDATE PHIEU_NHAP SET TrangThai = 'DA_DUYET', MaQL_Duyet = 'QL001' WHERE MaPhieuNhap IN ('PN2026-0001','PN2026-0003');
UPDATE PHIEU_NHAP SET TrangThai = 'DA_DUYET', MaQL_Duyet = 'QL002' WHERE MaPhieuNhap = 'PN2026-0002';

-- ----- Phiếu xuất mẫu -----
INSERT INTO PHIEU_XUAT (MaPhieuXuat, NgayXuat, NoiNhan, LyDo, TrangThai, MaKho, MaNV_Lap, MaQL_Duyet) VALUES
('PX2026-0001', '2026-11-10', N'Đại lý Hoàng Gia – Quận 7, TP.HCM', N'Giao đơn hàng định kỳ',   'CHO_DUYET', 'K001', 'NV005', NULL),
('PX2026-0002', '2026-11-12', N'Hệ thống siêu thị khu vực Biên Hòa', N'Bổ sung hàng khuyến mãi', 'CHO_DUYET', 'K002', 'NV004', NULL);

INSERT INTO CHI_TIET_PHIEU_XUAT (MaPhieuXuat, MaSP, SoLuongXuat, ViTriLayHang) VALUES
('PX2026-0001', 'SP001', 1200, N'A1-01'),
('PX2026-0001', 'SP002',  600, N'A1-02'),
('PX2026-0002', 'SP003',  800, N'C1-01'),
('PX2026-0002', 'SP004',  500, N'C1-02');

UPDATE PHIEU_XUAT SET TrangThai = 'DA_DUYET', MaQL_Duyet = 'QL001' WHERE MaPhieuXuat = 'PX2026-0001';
UPDATE PHIEU_XUAT SET TrangThai = 'DA_DUYET', MaQL_Duyet = 'QL002' WHERE MaPhieuXuat = 'PX2026-0002';
GO

/* ---------- Kiểm tra nhanh ---------- */
-- SELECT * FROM vw_TonKhoChiTiet ORDER BY MaKho, MaSP;
-- SELECT * FROM vw_SanPhamDuoiMucToiThieu;
-- SELECT * FROM vw_SucChuaKho;
-- SELECT * FROM vw_LoHangSapHetHan ORDER BY HanSuDung;