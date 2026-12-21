# M4 — F4 배선 전기 특성 (FR-4.1 ~ FR-4.5)

실행: `run_m4.m` (약 5~8분, Simscape 시뮬레이션 포함). 테스트: `runtests('M4_F4_si/tests')` — 5/5 통과.

## 파일
| 파일 | 역할 |
|---|---|
| params_si.m | 기판(er 4.4, h 1.51 mm, 35 µm Cu), ESP32 드라이버, 부하, 판정 기준 |
| microstrip.m | Hammerstad–Jensen 마이크로스트립 Z0 / eeff / 지연 |
| net_graph.m | 트랙을 노드-엣지 그래프로 변환(T 분기 분할, 패드 매핑) |
| si_table.m | 넷별 길이·Z0·지연·DC 저항·반대층 GND 커버율 (FR-4.1, 4.5) |
| ir_drop.m | +5V/+3V3 전압 강하 (희소 컨덕턴스 행렬) (FR-4.2) |
| line_sim.m | Simscape R-L-C 사다리 선로 + 드라이버/부하 과도 해석 (FR-4.3) |
| crosstalk.m | 결합 구간 NEXT 근사 (FR-4.4) |

## 주요 결과
- 0.25 mm 선로: Z0 127.7 Ω (er 4.3–4.5 → 126.5–129.0), 5.74 ps/mm
- IR drop: +5V 최대 2.52 mV (0.053 %), +3V3 0.134 mV → 기준 2 % 통과
- FSYNC (tr 2 ns): 오버슈트 R11 1.0 / R12 7.9 / R13 4.4 / R14 10.2 %, 도착 편차 0.075 ns, 트랜지스터 ON 편차 0.053 ns
  - 정상상태 3.0235 V = 손계산 일치. 부하가 1 kΩ 베이스 저항이라 베이스 파형엔 링잉이 거의 안 보임
- PPS_3V3 / GPRMC_TTL (CMOS 부하, 종단 없음): tr 2 ns에서 오버슈트 18 / 26 %, tr 5 ns에서 6 / 8 %
- 크로스토크: +3V3–CAM1_L1 5.7 mm 결합, NEXT 약 2.2 % (DC 넷이라 실영향 없음). 신호-신호 결합은 CAM3/CAM4 0.25 mm, 0.09 %

## 산출물 (reports/)
m4_net_si.csv, m4_ir_drop.csv, m4_ringing.csv, m4_crosstalk.csv, m4_fsync_waveforms.png, m4_ir_drop_5v.png, m4_results.mat

## 가정·한계
- ESP32 출력 Rout 30 Ω, 엣지 1/2/5 ns는 추정(데이터시트 실측 없음). 실제 GPIO 엣지는 대개 2~5 ns
- GND는 이상 기준면으로 가정(실제 커버율 50–91 %), 비아 인덕턴스 미포함
- 크로스토크는 해석식 근사(전장 해석 아님). FSYNC 배선의 전자기(MoM) 검증은 M6(FR-4.6)에서 수행했고, 이 단계의 선로 모델(128 Ω)과 맞음
