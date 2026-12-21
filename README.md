# camsync_sim — camsync rev B MATLAB/Simulink 해석 환경

PRD: `../camsync_revB_gerber_2026-11-10/output/camsync_MATLAB_Simulink_PRD.pdf` (v0.4)

| 폴더 | 단계 | 내용 |
|---|---|---|
| `M1_F2_gerber` | M1 | 거버·드릴 파서, board.mat, 시각화, 넷리스트 대조 |
| `M2_F1_mech` | M2 | 사이버덱(확정 STEP 2026-12-14) + 보드 기구 모델, 진동, 높이 간섭 |
| `M3_F2_dfm` | M3 | 사양 치수 검사, 커넥터 대조, 단순화 거버 |
| `M4_F4_si` | M4 | 임피던스·지연·IR 강하·링잉·크로스토크 |
| `M5_F3_timing` | M5 | 동기 타이밍, 스큐 몬테카를로, GPRMC, Line1 |
| `M6_ext` | M6 | 트랜지스터 소자 모델, 배선 전자기(MoM), 기판 유한요소 |
| `data` | 공통 | params_board.m, board.mat, 기준 넷리스트 |

각 단계 폴더에 `run_mX.m`, `tests/`, `reports/`(결과 CSV·그림·결과정리 PPT), `README.md`가 있다.

## 실행
- 전체: `run_all` (단계별: `run_m1` … `run_m6`, 시험: `runtests('Mx_.../tests')`)
- 거버 원본은 이 폴더의 형제 폴더 `../camsync_revB_gerber_2026-11-10`에서 읽는다 (읽기 전용, 저장소에 포함하지 않음). 경로는 `data/params_board.m`의 `gerberDir`
- 사이버덱 형상은 `M2_F1_mech/data/deck_step_solids.csv`(STEP에서 추출)만 쓴다. STEP이 바뀌면 `M2_F1_mech/tools/step_bbox.py`로 다시 만든다
- Simulink 캐시(.slxc, slprj)는 `cache/`로 모이며 저장소에서 제외한다

## 필요 환경
MATLAB R2025b, Simulink, Simscape, Simscape Multibody, Simscape Electrical, Statistics and Machine Learning, Parallel Computing, RF PCB Toolbox(+RF Toolbox), Partial Differential Equation Toolbox
