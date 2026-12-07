import pymysql, json, sys, os
conn = pymysql.connect(host='127.0.0.1', port=3407, user='root', password=os.environ.get('CGV_TEST_DB_PASSWORD', ''), database='cgv_db', charset='utf8mb4', autocommit=True)
out = []
def run(label, sql):
    cur = conn.cursor()
    try:
        cur.execute(sql)
        sets = []
        while True:
            if cur.description:
                cols = [d[0] for d in cur.description]
                sets.append({'cols': cols, 'rows': [[str(v) for v in r] for r in cur.fetchall()]})
            if not cur.nextset():
                break
        res = {'ok': True, 'sets': sets, 'rowcount': cur.rowcount}
    except pymysql.MySQLError as e:
        res = {'ok': False, 'errno': e.args[0], 'msg': e.args[1]}
    out.append({'label': label, 'sql': sql, **res})
    print('==', label, '|', sql.replace('\n', ' ')[:110])
    if res['ok']:
        for s in res['sets']:
            print('  ', s['cols'])
            for r in s['rows']:
                print('  ', r)
        if not res['sets']:
            print('   OK, rowcount', res['rowcount'])
    else:
        print('   ERROR', res['errno'], res['msg'])
P = [
 ('2.1 them hop le', "CALL sp_ThemPhim('Phim thử nghiệm', 120, '2026-12-01', 'Tiếng Việt', NULL, NULL, NULL, 'T13', 'SAP_CHIEU', NULL, '[1,2]', '[\"Diễn viên A\"]', @ma)"),
 ('2.1 ma moi', "SELECT @ma, (SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim=@ma) g, (SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim=@ma) a"),
 ('2.1 the loai sai', "CALL sp_ThemPhim('X', 90, '2026-12-01', 'Tiếng Việt', NULL, NULL, NULL, 'P', 'SAP_CHIEU', NULL, '[999]', NULL, @x)"),
 ('2.1 trung phim', "CALL sp_ThemPhim('Inception', 148, '2026-10-24', 'Tiếng Anh', NULL, NULL, NULL, 'T13', 'DANG_CHIEU', NULL, '[1]', NULL, @x)"),
 ('2.1 sua thoi luong', "CALL sp_SuaPhim(4, 'Spirited Away', 130, '2026-10-31', 'Tiếng Nhật', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL)"),
 ('2.1 xoa phim co suat', "CALL sp_XoaPhim(1)"),
 ('2.1 xoa phim 8', "CALL sp_XoaPhim(8)"),
 ('2.1 sau xoa 8', "SELECT (SELECT COUNT(*) FROM MOVIE WHERE MaPhim=8),(SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim=8),(SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim=8)"),
 ('2.1 sua phim moi', "CALL sp_SuaPhim(@ma, 'Phim thử nghiệm (sửa)', 125, '2026-12-01', 'Tiếng Việt', 'Mô tả mới', NULL, NULL, 'T16', NULL, 'Đạo diễn A', '[1]', NULL)"),
 ('2.1 sau sua', "SELECT TenPhim, ThoiLuong, GioiHanDoTuoi, TrangThaiChieu, (SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim=@ma) g, (SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim=@ma) a FROM MOVIE WHERE MaPhim=@ma"),
 ('2.1 xoa phim moi', "CALL sp_XoaPhim(@ma)"),
 ('2.2.1 chong lan', "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D','TOI','2026-06-01','2026-07-01',99000,1,1)"),
 ('2.2.1 tiep giap', "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D','TOI','2027-01-01','2028-01-01',99000,1,1)"),
 ('2.2.1 don dep', "DELETE FROM PRICE_RULE WHERE HieuLucTu='2027-01-01' AND MucGia=99000"),
 ('2.2.2 ban dau', "SELECT MaRap, SoPhong, SucChua FROM SCREENING_ROOM"),
 ('2.2.2 them 2 ghe', "INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (3,1,'E',1,1),(3,1,'E',2,1)"),
 ('2.2.2 sau them', "SELECT SucChua FROM SCREENING_ROOM WHERE MaRap=3 AND SoPhong=1"),
 ('2.2.2 xoa', "DELETE FROM SEAT WHERE MaRap=3 AND SoPhong=1 AND KyHieuHang='E'"),
 ('2.2.2 sau xoa', "SELECT SucChua FROM SCREENING_ROOM WHERE MaRap=3 AND SoPhong=1"),
 ('2.2.2 phong moi', "INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong, SucChua) VALUES (3,2,'THUONG',500)"),
 ('2.2.2 sau phong moi', "SELECT SucChua FROM SCREENING_ROOM WHERE MaRap=3 AND SoPhong=2"),
 ('2.2.2 don dep', "DELETE FROM SCREENING_ROOM WHERE MaRap=3 AND SoPhong=2"),
 ('2.3 search all', "CALL sp_SearchMovies(NULL,NULL,NULL,NULL)"),
 ('2.3 search mat biec', "CALL sp_SearchMovies('mat biec',NULL,NULL,NULL)"),
 ('2.3 search genre 2', "CALL sp_SearchMovies(NULL,2,NULL,NULL)"),
 ('2.3 search rap1 0711', "CALL sp_SearchMovies(NULL,NULL,1,'2026-11-07')"),
 ('2.3 search rap2 0911', "CALL sp_SearchMovies(NULL,NULL,2,'2026-11-09')"),
 ('2.3 tk 11/2026', "CALL sp_ThongKeLapDayGhe(11,2026,NULL,NULL,'2026-11-06 10:25:00')"),
 ('2.3 tk nguong 10', "CALL sp_ThongKeLapDayGhe(11,2026,NULL,10,'2026-11-06 10:25:00')"),
 ('2.3 tk nguong 5 now', "CALL sp_ThongKeLapDayGhe(NULL,NULL,NULL,5,NULL)"),
 ('2.3 tk thang sai', "CALL sp_ThongKeLapDayGhe(13,2026,NULL,NULL,NULL)"),
 ('2.3 tk thieu nam', "CALL sp_ThongKeLapDayGhe(11,NULL,NULL,NULL,NULL)"),
 ('2.3 tk phim sai', "CALL sp_ThongKeLapDayGhe(NULL,NULL,999,NULL,NULL)"),
 ('2.3 tk ty le sai', "CALL sp_ThongKeLapDayGhe(NULL,NULL,NULL,150,NULL)"),
 ('2.4 gia', "SELECT fn_GiaVeApDung(8,1,1), fn_GiaVeApDung(8,1,2), fn_GiaVeApDung(8,2,1)"),
 ('2.4 gia suat sai', "SELECT fn_GiaVeApDung(999,1,1)"),
 ('2.4 diem', "SELECT fn_AvailablePoints(11), fn_AvailablePoints(12), fn_AvailablePoints(13), fn_AvailablePoints(14), fn_AvailablePoints(15), fn_AvailablePoints(16), fn_AvailablePoints(17), fn_AvailablePoints(18), fn_AvailablePoints(19), fn_AvailablePoints(20)"),
 ('2.4 diem admin', "SELECT fn_AvailablePoints(1)"),
 ('2.4 diem 999', "SELECT fn_AvailablePoints(999)"),
 ('2.4 diem null', "SELECT fn_AvailablePoints(NULL)"),
]
for l, s in P:
    run(l, s)
json.dump(out, open(sys.argv[1], 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
