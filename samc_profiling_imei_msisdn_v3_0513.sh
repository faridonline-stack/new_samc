##30 06 2 * * sh /home/paas/tmp_basic_sdr/shell/samc_profiling_imei_msisdn_v3_0513.sh  > /home/paas/tmp_basic_sdr/result/samc_profiling_imei_msisdn_v3.log  2>&1
#!/bin/bash
##${prevMonth}10: 添加信令面单据计算，简化脚本复杂度，优化TOP1站点逻辑
#mkdir /home/paas/tmp_basic_sdr
#mkdir /home/paas/tmp_basic_sdr/result/
#mkdir /home/paas/tmp_basic_sdr/shell/
#mkdir /home/paas/tmp_basic_sdr/sql/


# 默认上个月数据,格式202407
prevMonth=$(date -d last-month +%Y%m)

#入参格式202408 specify the exact month or last month
if [[ $1 != "" ]]; then
prevMonth=$1
fi

source /opt/client/bigdata_env
kinit -kt /opt/client/keytab/ossuser.keytab ossuser
carbon="/opt/client/Fiber/bin/fiber-beeline Carbon_Query_XDR"
#carbon="/opt/client/Fiber/bin/fiber-beeline ossuserCarbon_Query_XDR"

path1=/home/paas/tmp_basic_sdr/result/
path2=/home/paas/tmp_basic_sdr/shell/
path3=/home/paas/tmp_basic_sdr/sql/


# 1.Based on MSISDN monthly table基于MSISDN 月表
# ========================================================

#!/bin/bash
##可以批量跑多天数据
#n=1
# today=$(date +%Y%m%d)
# enddate=$(date -d "$today -1 day" +%Y%m%d)
# startdate=$(date -d "$today -$n day" +%Y%m%d)
###############p1
generate_file_P1(){
echo "
---------1.1.1  新建CS数据表 samc_temp_cdr_aiu_table_${prevMonth}_total  (74.62 seconds)
create table if not exists cs.samc_temp_cdr_aiu_table_${prevMonth}_total as
select flag, msisdn, imsi, imei, cgisai, csrat, sum(sumCALLDURATION) as sumCALLDURATION
from cs.samc_cdr_aiu_table_${prevMonth}
group by flag, msisdn, imsi, imei, cgisai, csrat;
" >$path3/P1.sql  && echo  "`date`  1. create P1.sql is done"
}

runfile_P1(){
$carbon  -f  $path3/P1.sql && echo  "`date`  1. run P1.sql is done"
sleep 3
}


###############p2

generate_file_P2(){
echo "
---------1.2.2  新建PS数据用户表 samc_temp_tommy_msisdn_traffic_${prevMonth} 

-- Part 1: 汇总 dt <= ${prevMonth}10 的数据 (64.484 seconds)
create table if not exists ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p1 as
select msisdn, imsi, ran_ne_id, rat, imei, cgisai, cast(sum(traffic) as decimal(30,2)) as total_traffic
from PS.samc_session_ps_user_plane_${prevMonth} 
where dt <= ${prevMonth}10
group by msisdn, imsi, ran_ne_id, rat, imei, cgisai;

-- Part 2: 汇总 ${prevMonth}10 < dt <= ${prevMonth}20 的数据 (70.637 seconds)
create table if not exists ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p2 as
select msisdn, imsi, ran_ne_id, rat, imei, cgisai, cast(sum(traffic) as decimal(30,2)) as total_traffic
from PS.samc_session_ps_user_plane_${prevMonth} 
where dt > ${prevMonth}10 and dt <= ${prevMonth}20
group by msisdn, imsi, ran_ne_id, rat, imei, cgisai;

-- Part 3: 汇总 dt > ${prevMonth}20 的数据 (10.439 seconds)
create table if not exists ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p3 as
select msisdn, imsi, ran_ne_id, rat, imei, cgisai, cast(sum(traffic) as decimal(30,2)) as total_traffic
from PS.samc_session_ps_user_plane_${prevMonth} 
where dt > ${prevMonth}20
group by msisdn, imsi, ran_ne_id, rat, imei, cgisai;

-- 合并所有分段表的数据，并进行总汇总(30.354 seconds)

create table if not exists ps.samc_temp_tommy_msisdn_traffic_${prevMonth} as
select msisdn, imsi, ran_ne_id, rat, imei, cgisai, cast(sum(total_traffic) as decimal(30,2)) as total_traffic
from (
    select * from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p1
    union all
    select * from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p2
    union all
    select * from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p3
) combined
group by msisdn, imsi, ran_ne_id, rat, imei, cgisai;


---------1.3.1  新建PS数据表信令表  samc_temp_tommy_msisdn_singal_${prevMonth} (84.936 seconds)


create table if not exists ps.samc_temp_tommy_msisdn_singal_${prevMonth} as
select msisdn, imsi, imei, cgisai, sum(xdr_cnt) as singal_cnt
from ps.samc_session_csps_singal_plane_${prevMonth}
group by msisdn, imsi, imei, cgisai;

" >$path3/P2.sql  && echo  "`date`  1. create P2.sql is done"
}

runfile_P2(){
$carbon  -f  $path3/P2.sql && echo  "`date`  1. run P2.sql is done"
sleep 3
}

###############p3

generate_file_P3(){
echo "
create table if not exists ps.samc_temp_tommy_msisdn_traffic_${prevMonth} as
select msisdn, imsi, ran_ne_id, rat, imei, cgisai, cast(sum(total_traffic) as decimal(30,2)) as total_traffic
from (
    select * from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p1
    union all
    select * from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p2
    union all
    select * from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p3
) combined
group by msisdn, imsi, ran_ne_id, rat, imei, cgisai;
" >$path3/P3.sql  && echo  "`date`  1. create P3.sql is done"
}

runfile_P3(){
$carbon  -f  $path3/P3.sql && echo  "`date`  1. run P3.sql is done"
sleep 3
}

###############p4

generate_file_P4(){
echo "

-------1.4.1  新建PS数据表协议类型  samc_temp_tommy_msisdn_category_${prevMonth} (71.231 seconds)
drop table if exists ps.samc_temp_tommy_msisdn_category_${prevMonth};
create table  if not exists  ps.samc_temp_tommy_msisdn_category_${prevMonth} as
select msisdn,prot_category,prot_type,app_id,cast(sum(traffic) as decimal(30,2)) as total_traffic
from
PS.samc_session_ps_user_plane_${prevMonth}
group by msisdn,prot_category,prot_type,app_id;

------------1.4.2  新建PS数据表APP表-------------
drop table if exists ps.samc_temp_tommy_msisdn_app_${prevMonth};
create table  if not exists  ps.samc_temp_tommy_msisdn_app_${prevMonth} as
select msisdn,
sum(case when app_id=4860  then traffic else 0 end)    Tiktok_traffic,
sum(case when app_id=1015  then traffic else 0 end)    Netflix_traffic,
sum(case when app_id=342   then traffic else 0 end)     YouTube_traffic,
sum(case when app_id=859   then traffic else 0 end)     WhatsApp_traffic,
sum(case when app_id=1181  then traffic else 0 end)    Instagram_traffic,
sum(case when app_id=829   then traffic else 0 end)     Facebook_traffic,
sum(case when app_id=11304 then traffic else 0 end)   Appsflyer_traffic,
sum(case when app_id=1765  then traffic else 0 end)    Telegram_Messenger_traffic,
sum(case when app_id=324   then traffic else 0 end)     Xvideos_traffic,
sum(case when app_id=31907 then traffic else 0 end)   Dstv_traffic,
sum(case when app_id=10636 then traffic else 0 end)   Pornhub_traffic,
sum(case when app_id=167 then traffic else 0 end)   HTTPS_traffic,
sum(case when app_id=8180 then traffic else 0 end)   QUIC_IETF_traffic,
sum(case when app_id=1030 then traffic else 0 end)   GooglePlay_traffic,
sum(case when app_id=5 then traffic else 0 end)   BitTorrent_traffic,
sum(case when app_id=1095 then traffic else 0 end)   Google_Common_traffic,
sum(case when app_id=1063 then traffic else 0 end)   MS_Common_traffic,
sum(case when app_id=985 then traffic else 0 end)   AppStore_traffic,
sum(case when app_id=1344 then traffic else 0 end)   AppleiCloud_traffic,
sum(case when app_id=973 then traffic else 0 end)   Twitter_traffic,
sum(case when app_id=261 then traffic else 0 end)   ITunes_traffic,
sum(case when app_id=219 then traffic else 0 end)   IKE_traffic,
sum(case when app_id=2838 then traffic else 0 end)   Xnxx_traffic,
sum(case when app_id=1428 then traffic else 0 end)   SnapChat_traffic,
sum(case when app_id=208 then traffic else 0 end)   SSL_traffic,
sum(case when app_id=849 then traffic else 0 end)    PlayStation_traffic,
sum(case when app_id=2270 then traffic else 0 end)   AmazonS3_traffic,
sum(case when app_id=6938 then traffic else 0 end)   MicrosoftTeams_traffic,
sum(case when app_id=2827 then traffic else 0 end)   Applovin_traffic,
--sum(case when  app_id=28240 then traffic else 0 end)    M_Pesa_traffic,
--sum(case when  app_id=20001 then traffic else 0 end)    My_safaricom_traffic,
sum(case when  app_id=13776 then traffic else 0 end)    Zoom_traffic,
sum(case when  app_id=853 then traffic else 0 end)      Xbox_traffic,
sum(case when app_id=881 then traffic else 0 end)       Opera_traffic,
sum(case when prot_category=6  then traffic else 0 end) Streaming_prot_traffic,
sum(case when prot_category=4  then traffic else 0 end) web_BROWSING_traffic,
sum(case when prot_category=9  then traffic else 0 end) EMAIL_traffic,
sum(case when prot_category=10  then traffic else 0 end) File_Access_traffic,
sum(case when prot_category=5  then traffic else 0 end) Game_traffic,
sum(case when prot_category=2  then traffic else 0 end) IM_traffic,
sum(case when prot_category=3  then traffic else 0 end) VOIP_traffic,
sum(case when prot_category=15  then traffic else 0 end) Stock_traffic,
sum(case when prot_category=18  then traffic else 0 end) SNS_traffic,
sum(case when prot_category=40  then traffic else 0 end) Navigation_traffic,
sum(case when prot_category=30  then traffic else 0 end) Finance_traffic,
sum(case when prot_category=17  then traffic else 0 end) Other_traffic,
sum(case when prot_category=1  then traffic else 0 end)  P2P_traffic
from ps.samc_session_ps_user_plane_${prevMonth} 
group by msisdn;


------------1.4.3---获取流量指标指标----(55.519 seconds)------------------

drop table if exists ps.samc_temp_marketing_rat_traffic_${prevMonth};
create table if not exists  ps.samc_temp_marketing_rat_traffic_${prevMonth} as
select msisdn,
sum(traffic) as total_traffic,
sum(case when rat=9 then traffic else 0 end) as total_5G_traffic,
sum(case when rat=6 then traffic else 0 end) as total_4G_traffic,
sum(case when rat=1 then traffic else 0 end) as total_3G_traffic,
sum(case when rat=2 then traffic else 0 end) as total_2G_traffic
from ps.samc_session_ps_user_plane_${prevMonth}
group by msisdn;

" >$path3/P4.sql  && echo  "`date`  1. create P4.sql is done"
}

runfile_P4(){
$carbon  -f  $path3/P4.sql && echo  "`date`  1. run P4.sql is done"
sleep 3
}


###############p5

generate_file_P5(){
echo "

---------1.5.1  新建PS数据表指标表  samc_temp_tommy_msisdn_KPI_${prevMonth} (145.185 seconds)

drop table if exists ps.samc_temp_tommy_msisdn_KPI_${prevMonth};

create table if not exists ps.samc_temp_tommy_msisdn_KPI_${prevMonth} as
select 
    msisdn,
    sum(coalesce(L4_UL_THROUGHPUT, 0) + coalesce(L4_DW_THROUGHPUT, 0)) as traffic,
    sum(coalesce(L4_UL_THROUGHPUT, 0)) as L4_UL_THROUGHPUT,
    sum(coalesce(L4_DW_THROUGHPUT, 0)) as L4_DW_THROUGHPUT,
    sum(datatrans_ul_duration + datatrans_dw_duration) / 1000 as Usage_Duration_Data_s,
    
    -- Streaming related calculations
    sum(case when tabletype = 'STREAMING' then l7_dw_goodput_full_mss else 0 end) as streaming_l7_dw_goodput_full_mss,
    sum(case when tabletype = 'STREAMING' then datatrans_dw_duration else 0 end) as streaming_datatrans_dw_duration,
    sum(case when tabletype = 'STREAMING' then l7_ul_goodput_full_mss else 0 end) as streaming_l7_ul_goodput_full_mss,
    sum(case when tabletype = 'STREAMING' then datatrans_ul_duration else 0 end) as streaming_datatrans_ul_duration,
    sum(case when tabletype = 'STREAMING' then L4_DW_THROUGHPUT else 0 end) as streaming_L4_DW_THROUGHPUT,
    sum(case when tabletype = 'STREAMING' then L4_UL_THROUGHPUT else 0 end) as streaming_L4_UL_THROUGHPUT,

    -- Avoid division by zero for throughput calculation
    case 
        when sum(case when tabletype = 'STREAMING' then datatrans_dw_duration else 0 end) > 0 
        then sum(case when tabletype = 'STREAMING' then l7_dw_goodput_full_mss else 0 end) / 
             sum(case when tabletype = 'STREAMING' then datatrans_dw_duration else 0 end) * 8000 / 1024 / 1024
        else 0
    end as Streaming_Browsing_Download_Throughput_Mbps,
    
    -- Other streaming metrics
    sum(case when tabletype = 'STREAMING' then ott_delay_times else 0 end) as streaming_ott_delay_times,
    sum(case when tabletype = 'STREAMING' then ott_total_delay else 0 end) as streaming_ott_total_delay,
    sum(case when tabletype = 'STREAMING' then ott_dl_duration else 0 end) as streaming_ott_dl_duration,
    sum(case when tabletype = 'STREAMING' then ott_dl_Trhoughput else 0 end) as streaming_ott_dl_Trhoughput,
    sum(case when tabletype = 'STREAMING' then throughput_den_s else 0 end) as streaming_throughput_den_s,
    sum(case when tabletype = 'STREAMING' then throughput_mol_kb else 0 end) as streaming_throughput_mol_kb,
    sum(case when tabletype = 'STREAMING' then delay_mol_ms else 0 end) as streaming_delay_mol_ms,
    sum(case when tabletype = 'STREAMING' then delay_den_time else 0 end) as streaming_delay_den_time,

    -- Packet loss and RTT metrics
    sum(USER_PROBE_UL_LOST_PKT) as USER_PROBE_UL_LOST_PKT,
    sum(SERVER_PROBE_UL_LOST_PKT) as SERVER_PROBE_UL_LOST_PKT,
    sum(SERVER_PROBE_DW_LOST_PKT) as SERVER_PROBE_DW_LOST_PKT,
    sum(USER_PROBE_DW_LOST_PKT) as USER_PROBE_DW_LOST_PKT,
    sum(TCP_UL_PACKAGES_WITHPL) as TCP_UL_PACKAGES_WITHPL,
    sum(TCP_DW_PACKAGES_WITHPL) as TCP_DW_PACKAGES_WITHPL,

    -- RTT calculations
    sum(AVG_UL_RTT * UL_RTT_STAT_NUM) / nullif(sum(UL_RTT_STAT_NUM), 0) as AVG_UL_RTT,
    sum(AVG_DW_RTT * DW_RTT_STAT_NUM) / nullif(sum(DW_RTT_STAT_NUM), 0) as AVG_DW_RTT,
    
    sum(UL_RTT_STAT_NUM) as UL_RTT_STAT_NUM,
    sum(DW_RTT_STAT_NUM) as DW_RTT_STAT_NUM
from PS.samc_session_ps_user_plane_${prevMonth}
group by msisdn;



" >$path3/P5.sql  && echo  "`date`  1. create P5.sql is done"
}

runfile_P5(){
$carbon  -f  $path3/P5.sql && echo  "`date`  1. run P5.sql is done"
sleep 3
}



###############p6

generate_file_P6(){
echo "


-----1.6.1  按照imei的支持的模式，取最高的一条  (81.456 seconds)
drop table if exists ps.samc_temp_marketing_total_user_${prevMonth};

CREATE TABLE IF NOT EXISTS ps.samc_temp_marketing_total_user_${prevMonth} AS
SELECT 
    msisdn, imei, imsi, TER_MODENAME
FROM (
    SELECT 
        msisdn, imei, imsi, TER_MODENAME,
        ROW_NUMBER() OVER (PARTITION BY msisdn ORDER BY TER_MODENAME DESC) AS rown
    FROM (
        SELECT 
            msisdn, imei, imsi,
            CASE 
                WHEN SUBSTR(TER_MODENAME, -2) = 'NR' THEN '5G'
                WHEN SUBSTR(TER_MODENAME, -3) = 'LTE' THEN '4G'
                WHEN SUBSTR(TER_MODENAME, -2) = '3G' THEN '3G'
                ELSE '2G'
            END AS TER_MODENAME
        FROM (
            SELECT msisdn, imei, imsi 
            FROM cs.samc_temp_cdr_aiu_table_${prevMonth}_total 
            GROUP BY msisdn, imei, imsi
            
            UNION
            
            SELECT msisdn, imei, imsi 
            FROM ps.samc_temp_tommy_msisdn_traffic_${prevMonth} 
            GROUP BY msisdn, imei, imsi
            
            UNION
            
            SELECT msisdn, imei, imsi
            FROM (
                SELECT 
                    msisdn, imei, imsi,
                    ROW_NUMBER() OVER (PARTITION BY msisdn ORDER BY cnt DESC) AS rn
                FROM (
                    SELECT 
                        msisdn, imei, imsi, COUNT(1) AS cnt 
                    FROM ps.samc_session_csps_singal_plane_${prevMonth} 
                    GROUP BY msisdn, imei, imsi
                )
            ) 
            WHERE rn = 1
        ) t1
        LEFT JOIN nethouse.dim_terminal t2 
        ON SUBSTR(t1.imei, 1, 8) = t2.tac
    ) a
) 
WHERE rown = 1;





------1.6.2---用户网络类型  (65.839 seconds)

drop table if exists ps.samc_temp_marketing_user_type_${prevMonth};

create table if not exists ps.samc_temp_marketing_user_type_${prevMonth} as
select msisdn, rat as user_network_type 
from (
    select msisdn, rat, row_number() over (partition by msisdn order by rat desc) as rn 
    from (
        -- 从 `ps.samc_temp_tommy_msisdn_traffic_${prevMonth}` 中选择用户和网络类型
        select msisdn, 
               case 
                   when rat = '1' then '3G' 
                   when rat = '6' then '4G' 
                   when rat = '9' then '5G' 
                   when rat = '2' then '2G' 
               end as rat
        from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}  
        group by msisdn, rat
        
        union
        
        -- 从 `cs.samc_temp_cdr_aiu_table_${prevMonth}_total` 中选择用户和网络类型
        select msisdn, 
               case 
                   when csrat = 1 then '3G'  
                   when csrat = 0 then '2G' 
                   when flag in ('CDR_IMS_MOC', 'CDR_IMS_MTC') then '4G'  
               end as rat 
        from cs.samc_temp_cdr_aiu_table_${prevMonth}_total 
        group by msisdn, csrat, flag
    ) t
    group by msisdn, rat
) u
where rn = 1
group by msisdn, rat;


--------------1.7.1 取PS流量最高cgisai小区(5G NSA 流量统计在锚点小区）(27.249 seconds)

drop table if exists ps.samc_temp_marketing_user_1stps_cgisai_${prevMonth};

create table if not exists ps.samc_temp_marketing_user_1stps_cgisai_${prevMonth} as
select msisdn, cgisai_ps1st, cell_name_ps1st
from (
    select msisdn, x.cgisai as cgisai_ps1st, cell_name as cell_name_ps1st, total_traffic,
           row_number() over (partition by msisdn order by total_traffic desc) as rown
    from ps.samc_temp_tommy_msisdn_traffic_${prevMonth} x
    LEFT JOIN (
        SELECT CGISAI, cell_name 
        FROM nethouse.dim_loc_cgisai 
        GROUP BY CGISAI, cell_name
    ) Y ON x.CGISAI = Y.CGISAI
) t
where rown = 1;




--------------1.7.2 获取cS话务最高cgisai小区  ps.temp_marketing_user_1stcs_cgisai_${prevMonth} (含volte)(44.583 seconds)

drop table if exists ps.samc_temp_marketing_user_1stcs_cgisai_${prevMonth};

create table if not exists ps.samc_temp_marketing_user_1stcs_cgisai_${prevMonth} as
select msisdn, cgisai_cs1st, cell_name_cs1st
from (
    select msisdn, x.cgisai as cgisai_cs1st, cell_name as cell_name_cs1st, sumCALLDURATION,
           row_number() over (partition by msisdn order by sumCALLDURATION desc) as rown
    from cs.samc_temp_cdr_aiu_table_${prevMonth}_total x
    LEFT JOIN (
        SELECT CGISAI, cell_name 
        FROM nethouse.dim_loc_cgisai 
        GROUP BY CGISAI, cell_name
    ) Y ON x.CGISAI = Y.CGISAI
) t
where rown = 1;

--------------1.7.3 获取信令话务最高cgisai小区 (40.333 seconds)

drop table if exists ps.samc_temp_marketing_user_1stsig_cgisai_${prevMonth};

create table if not exists ps.samc_temp_marketing_user_1stsig_cgisai_${prevMonth} as
select msisdn, cgisai_sig1st, cell_name_sig1st
from (
    select msisdn, x.cgisai as cgisai_sig1st, cell_name as cell_name_sig1st, singal_cnt,
           row_number() over (partition by msisdn order by singal_cnt desc) as rown
    from ps.samc_temp_tommy_msisdn_singal_${prevMonth} x
    LEFT JOIN (
        SELECT CGISAI, cell_name 
        FROM nethouse.dim_loc_cgisai 
        GROUP BY CGISAI, cell_name
    ) Y ON x.CGISAI = Y.CGISAI
) t
where rown = 1;


----------1.8.1--获取PS流量site（2345G） (58.32 seconds)

drop table if exists ps.samc_temp_marketing_user_site_traffic_${prevMonth};
create table if not exists  ps.samc_temp_marketing_user_site_traffic_${prevMonth}

WITH TABLE_5G AS (SELECT MSISDN, ne_name as site_name,SUM(traffic) AS TRAFFIC FROM
(SELECT ran_ne_id,MSISDN,SUM(total_traffic) AS TRAFFIC FROM  ps.samc_temp_tommy_msisdn_traffic_${prevMonth} WHERE RAT=9 GROUP BY RAN_ne_id,MSISDN) X
LEFT JOIN (SELECT ne_name,RAN_ne_id FROM NETHOUSE.CFG_GNODEB_IP GROUP BY ne_name,RAN_ne_id) Y ON X.RAN_ne_id=Y.ran_ne_id
GROUP BY MSISDN, ne_name),

TABLE_234G AS (SELECT MSISDN, site_name,SUM(TRAFFIC) AS TRAFFIC FROM
(SELECT CGISAI,MSISDN,SUM(total_traffic) AS TRAFFIC  FROM ps.samc_temp_tommy_msisdn_traffic_${prevMonth}
WHERE RAT in (0,1,2,6) GROUP BY CGISAI,MSISDN) X
LEFT JOIN  (SELECT CGISAI, site_name FROM nethouse.dim_loc_cgisai GROUP BY CGISAI,site_name) Y ON X.CGISAI=Y.CGISAI
WHERE site_name<>'' and x.cgisai <>''
GROUP BY MSISDN, site_name)
select msisdn,site_name, traffic ,
row_number() over (partition by msisdn order by traffic desc) as rown
from(
select msisdn  ,site_name,sum(traffic) as traffic from
 (SELECT MSISDN, site_name, TRAFFIC from table_5G
union  select MSISDN, site_name, TRAFFIC from table_234G)
group by msisdn,site_name);




----- 1.8.2获取PS流量最高 top 5 site_name
--create table ps.samc_temp_marketing_user_psTOP5_site_name_${prevMonth} (22.118 seconds)


drop table if exists ps.samc_temp_marketing_user_psTOP5_site_name_${prevMonth};
create table if not exists  ps.samc_temp_marketing_user_psTOP5_site_name_${prevMonth}
select a.msisdn ,site_name_psTOP1,traffic_pstop1,site_name_psTOP2,traffic_pstop2,site_name_psTOP3,traffic_pstop3, site_name_psTOP4,traffic_pstop4,site_name_psTOP5,traffic_pstop5 from
(          select msisdn, site_name  as site_name_psTOP1, traffic  as traffic_pstop1 from ps.samc_temp_marketing_user_site_traffic_${prevMonth} where rown=1) a
left join (select msisdn, site_name  as site_name_psTOP2, traffic  as traffic_pstop2 from ps.samc_temp_marketing_user_site_traffic_${prevMonth} where rown=2) b on a.msisdn=b.msisdn
left join (select msisdn, site_name  as site_name_psTOP3, traffic  as traffic_pstop3 from ps.samc_temp_marketing_user_site_traffic_${prevMonth} where rown=3) c on a.msisdn=c.msisdn
left join (select msisdn, site_name  as site_name_psTOP4, traffic  as traffic_pstop4 from ps.samc_temp_marketing_user_site_traffic_${prevMonth} where rown=4) d on a.msisdn=d.msisdn
left join (select msisdn, site_name  as site_name_psTOP5, traffic  as traffic_pstop5 from ps.samc_temp_marketing_user_site_traffic_${prevMonth} where rown=5) e on a.msisdn=e.msisdn
where a.msisdn is not null;



-------------1.8.3 -获取cS话务最高site_name(含volte)--------(31.795 seconds)
drop table if exists  ps.samc_temp_marketing_user_1stcs_site_name_${prevMonth};

CREATE TABLE if not exists  ps.samc_temp_marketing_user_1stcs_site_name_${prevMonth} AS
SELECT msisdn, site_name AS site_name_cs1st
FROM (	
  SELECT msisdn, site_name, sumCALLDURATION,
  ROW_NUMBER() OVER (PARTITION BY msisdn ORDER BY sumCALLDURATION DESC) AS rown
  FROM (
    SELECT msisdn, site_name, SUM(sumCALLDURATION) AS sumCALLDURATION
    FROM (
      SELECT x.msisdn, y.site_name, x.sumCALLDURATION
      FROM cs.samc_temp_cdr_aiu_table_${prevMonth}_total x
      LEFT JOIN nethouse.dim_loc_cgisai y
      ON x.cgisai = y.cgisai
    ) subquery
    GROUP BY msisdn, site_name
  ) subquery2
) subquery3
WHERE rown = 1;




-----------1.8.4----cS 通话时长和短信条数(成功)(26.411 seconds)

drop table if exists ps.samc_temp_marketing_voice_moc_dur_${prevMonth};
create table if not exists  ps.samc_temp_marketing_voice_moc_dur_${prevMonth} as
select msisdn,
sum(case when flag in('CDR_AIU_MOC', 'CDR_AIU_MTC') then (sumCALLDURATION )/60 else 0 end) as Total_Volume_Voice_m,
sum(case when flag ='CDR_AIU_MOC' then (sumCALLDURATION )/60 else 0 end) as                   MOC_Volume_Voice_m,
sum(case when flag ='CDR_AIU_MTC' then (sumCALLDURATION )/60 else 0 end) as                   MTC_Volume_Voice_m,
sum(case when flag ='CDR_AIU_MOC' and csrat=1 then (sumCALLDURATION )/60 else 0 end) as       MOC_3G_Volume_Voice_m,
sum(case when flag ='CDR_AIU_MTC' and csrat=1 then (sumCALLDURATION )/60 else 0 end) as       MTC_3G_Volume_Voice_m,
sum(case when flag ='CDR_AIU_MOC' and csrat=0 then (sumCALLDURATION )/60 else 0 end) as       MOC_2GVolume_Voice_m,
sum(case when flag ='CDR_AIU_MTC' and csrat=0 then (sumCALLDURATION )/60 else 0 end) as       MTC_2GVolume_Voice_m,
sum(case when flag ='CDR_IMS_MOC' then (sumCALLDURATION )/60 else 0 end) as                   MOC_Volume_Volte_m,
sum(case when flag ='CDR_IMS_MTC' then (sumCALLDURATION )/60 else 0 end) as                   MTC_Volume_Volte_m,
sum(case when flag ='TDR_AIU_MOSMS' then 1 else 0 end) as                                     send_SMS_count,
sum(case when flag ='TDR_AIU_MTSMS' then 1 else 0 end) as                                     receive_SMS_count
from cs.samc_temp_cdr_aiu_table_${prevMonth}_total
group by msisdn;




------------1.8.6---信令最多的 site_name----------------------(43.13 seconds)


drop table if exists ps.samc_temp_marketing_user_1stsig_site_name_${prevMonth};

CREATE TABLE if not exists ps.samc_temp_marketing_user_1stsig_site_name_${prevMonth} AS
SELECT msisdn, site_name AS site_name_sig1st
FROM (
  SELECT msisdn, site_name, singal_cnt,
         ROW_NUMBER() OVER (PARTITION BY msisdn ORDER BY singal_cnt DESC) AS rown
  FROM (
    SELECT msisdn, site_name, SUM(singal_cnt) AS singal_cnt
    FROM (
      SELECT x.msisdn, y.site_name, x.singal_cnt
      FROM ps.samc_temp_tommy_msisdn_singal_${prevMonth} x
      LEFT JOIN nethouse.dim_loc_cgisai y
      ON x.cgisai = y.cgisai
    ) subquery
    GROUP BY msisdn, site_name
  ) subquery2
) subquery3
WHERE rown = 1;



---1.8.7 区域表ps.samc_temp_marketing_region2name_${prevMonth} (13.535 seconds)

drop table  if exists ps.samc_temp_marketing_region2name_${prevMonth};
create table if not exists  ps.samc_temp_marketing_region2name_${prevMonth}
select site_name,layer2name from
(select site_name,layer2name,row_number()over(partition by site_name order by layer2name desc) as rn
from nethouse.dim_loc_cgisai GROUP BY site_name,layer2name) where rn=1
group by site_name,layer2name;





----------------------------  MSISDN和IMEI关系表+TOP1NE/SITE表 (START) ----------------------------


--1.9.1 基于TOP1 SITE 站点流量识别常驻用户(含漫游用户)(122.118 seconds)

drop table if exists ps.samc_temp_csps_tac_base_${prevMonth}_top1NE;

create table if not exists ps.samc_temp_csps_tac_base_${prevMonth}_top1NE as
with ps as (
    select msisdn, ne, sum(traffic) as traffic
    from (
        select msisdn, cgisai, total_traffic as traffic 
        from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}
    ) a
    left join (
        select CGISAI as cgi_sai, SITE_NAME as ne 
        from nethouse.dim_loc_cgisai 
        group by CGISAI, SITE_NAME
    ) b on a.cgisai = b.cgi_sai
    group by msisdn, ne
    having sum(traffic) > 0
),

cs as (
    select msisdn, ne, sum(sumCALLDURATION) as sumCALLDURATION
    from (
        select msisdn, cgisai, sumCALLDURATION 
        from cs.samc_temp_cdr_aiu_table_${prevMonth}_total a
        where not exists (
            select msisdn 
            from ps b 
            where b.msisdn = a.msisdn
        )
    ) a
    left join (
        select CGISAI as cgi_sai, SITE_NAME as ne 
        from nethouse.dim_loc_cgisai 
        group by CGISAI, SITE_NAME
    ) b on a.cgisai = b.cgi_sai
    group by msisdn, ne
),

sig as (
    select msisdn, ne, sum(singal_cnt) as singal_cnt
    from (
        select msisdn, cgisai, singal_cnt 
        from ps.samc_temp_tommy_msisdn_singal_${prevMonth} a
        where not exists (
            select msisdn 
            from (select msisdn from cs union select msisdn from ps) b 
            where b.msisdn = a.msisdn
        )
    ) a
    left join (
        select CGISAI as cgi_sai, SITE_NAME as ne 
        from nethouse.dim_loc_cgisai 
        group by CGISAI, SITE_NAME
    ) b on a.cgisai = b.cgi_sai
    group by msisdn, ne
)

select msisdn, ne 
from (
    select msisdn, ne 
    from (
        select msisdn, ne, row_number() over (partition by msisdn order by traffic desc) as rowid 
        from ps
    ) where rowid = 1
    
    union
    
    select msisdn, ne 
    from (
        select msisdn, ne, row_number() over (partition by msisdn order by sumCALLDURATION desc) as rowid 
        from cs
    ) where rowid = 1
    
    union
    
    select msisdn, ne 
    from (
        select msisdn, ne, row_number() over (partition by msisdn order by singal_cnt desc) as rowid 
        from sig
    ) where rowid = 1
);



--1.9.2- [CS/PS基础表(TAC底座)]，MSISDN和IMEI对应关系不做处理，生成用户小区级7天汇总表和TOP1NE/SITE关系表(成功)

--drop table if exists ps.samc_temp_csps_tac_base_${prevMonth};
--
--
--create table  if not exists  ps.samc_temp_csps_tac_base_${prevMonth} as      
--select
-- t1.msisdn,t1.imsi,t1.imei,t1.nw_rat as rat,t1.cgisai
--,cell.cell_name,cell.site_name,cell.ne,cell.LAYER2NAME as region,cell.LAYER3NAME as city
--,sum(coalesce(traffic,0)) as USERCELL_TRAFFIC
--,sum(coalesce(CS_MOC,0)) as CS_MOC_DUR
--,sum(coalesce(CS_MTC,0)) as CS_MTC_DUR
--from(
--select msisdn,imsi,imei,case when rat=2 then 2 when rat=1 then 3 when rat=6 then 4 end as nw_rat,cgisai
--,sum(total_traffic) as traffic,0 CS_MOC,0 CS_MTC
--from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}
--group by msisdn,imsi,imei,nw_rat,cgisai
--union all
--select msisdn,imsi,imei,case when csrat=0 then 2 when csrat=1 then 3 end as nw_rat,cgisai
--,0 USERCELL_TRAFFIC
--,sum(case when flag='CDR_AIU_MOC' then sumCALLDURATION else 0 end) as CS_MOC
--,sum(case when flag='CDR_AIU_MTC' then sumCALLDURATION else 0 end) as CS_MTC
--from cs.samc_temp_cdr_aiu_table_${prevMonth}_total
--group by msisdn,imsi,imei,nw_rat,cgisai
--)t1
--left join (SELECT *,left(SITE_NAME,5) as ne FROM  nethouse.dim_loc_cgisai )  cell on cell.cgisai=t1.cgisai
--group by t1.msisdn,t1.imsi,t1.imei,t1.nw_rat,t1.cgisai,cell.cell_name,cell.site_name,cell.ne,cell.LAYER2NAME,cell.LAYER3NAME
--;
--
--
--
--
--
----1.9.3基于TOP1 SITE站点流量识别常驻用户(含漫游用户)---(成功)
--
--drop table if exists ps.samc_temp_csps_tac_base_${prevMonth}_top1Site;
--
--create table  if not exists ps.samc_temp_csps_tac_base_${prevMonth}_top1Site as
--select *
--from(
--select MSISDN,IMSI,IMEI,NE,SITE_NAME,REGION,RAT,USER_SITE_TRAFFIC
--,row_number() over(partition by msisdn order by USER_SITE_TRAFFIC desc) as rowid
--from(
--select MSISDN,IMSI,IMEI,NE,SITE_NAME,REGION,RAT,sum(USERCELL_TRAFFIC) as USER_SITE_TRAFFIC
--from ps.samc_temp_csps_tac_base_${prevMonth}
--group by MSISDN,IMSI,IMEI,NE,SITE_NAME,REGION,RAT
--)t1
--)t2
--where rowid=1
--;


------------1.10.1---获取流量使用情况----------------------(21.711 seconds)

drop table if exists ps.samc_temp_marketing_traffic_${prevMonth};
create table ps.samc_temp_marketing_traffic_${prevMonth} as
select 
T1.MSISDN,
T1.total_traffic,
T1.total_5G_traffic,
T1.total_4G_traffic,
T1.total_3G_traffic,
T1.total_2G_traffic,
T2.Tiktok_traffic,
T2.Netflix_traffic,
T2.YouTube_traffic,
T2.WhatsApp_traffic,
T2.Instagram_traffic,
T2.Facebook_traffic,
T2.Appsflyer_traffic,
T2.Telegram_Messenger_traffic,
T2.Xvideos_traffic,
T2.Dstv_traffic,
T2.Pornhub_traffic,
T2.HTTPS_traffic,
T2.QUIC_IETF_traffic,
T2.GooglePlay_traffic,
T2.BitTorrent_traffic,
T2.Google_Common_traffic,
T2.MS_Common_traffic,
T2.AppStore_traffic,
T2.AppleiCloud_traffic,
T2.Twitter_traffic,
T2.ITunes_traffic,
T2.IKE_traffic,
T2.Xnxx_traffic,
T2.SnapChat_traffic,
T2.SSL_traffic,
T2.PlayStation_traffic,
T2.AmazonS3_traffic,
T2.MicrosoftTeams_traffic,
T2.Applovin_traffic,
T2.Zoom_traffic,
T2.Xbox_traffic,
T2.Opera_traffic,
T2.Streaming_prot_traffic,
T2.web_BROWSING_traffic,
T2.EMAIL_traffic,
T2.File_Access_traffic,
T2.Game_traffic,
T2.IM_traffic,
T2.VOIP_traffic,
T2.Stock_traffic,
T2.SNS_traffic,
T2.Navigation_traffic,
T2.Finance_traffic,
T2.Other_traffic,
T2.P2P_traffic,
T3.Usage_Duration_Data_s,
T3.streaming_l7_dw_goodput_full_mss,
T3.streaming_datatrans_dw_duration,
T3.streaming_l7_ul_goodput_full_mss,
T3.streaming_datatrans_ul_duration,
T3.streaming_L4_DW_THROUGHPUT,
T3.streaming_L4_UL_THROUGHPUT,
T3.Streaming_Browsing_Download_Throughput_Mbps,
T3.streaming_ott_delay_times,
T3.streaming_ott_total_delay,
T3.streaming_ott_dl_duration,
T3.streaming_ott_dl_Trhoughput,
T3.streaming_throughput_den_s,
T3.streaming_throughput_mol_kb,
T3.streaming_delay_mol_ms,
T3.streaming_delay_den_time,
T3.USER_PROBE_UL_LOST_PKT,                      
T3.SERVER_PROBE_UL_LOST_PKT,                   
T3.SERVER_PROBE_DW_LOST_PKT,                    
T3.USER_PROBE_DW_LOST_PKT,                      
T3.TCP_UL_PACKAGES_WITHPL,                      
T3.TCP_DW_PACKAGES_WITHPL,                      
T3.AVG_UL_RTT,                                  
T3.AVG_DW_RTT,                                 
T3.UL_RTT_STAT_NUM,                             
T3.DW_RTT_STAT_NUM    
from ps.samc_temp_marketing_rat_traffic_${prevMonth} T1 
left join ps.samc_temp_tommy_msisdn_app_${prevMonth} T2 on T1.msisdn = T2.msisdn
left join ps.samc_temp_tommy_msisdn_KPI_${prevMonth} T3 on T1.msisdn = T3.msisdn;



------------1.10.2---生成汇总表----------------------(68.051 seconds)
drop table if exists ps.samc_temp_marketing_${prevMonth}_profiling_msisdn;
create table ps.samc_temp_marketing_${prevMonth}_profiling_msisdn as
select
'${prevMonth}' Data_Period,
t1.msisdn,
t1.imsi,t1.imei,
t1.TER_MODENAME Device_Capability,
t2.TER_TYPE_NAME_CHN Device_Type,
t2.TER_BRAND_NAME Device_Brand,
replace(t2.TER_MODEL_NAME,',','\;') Device_Model,
t2.TER_OS_TYPE_NAME Device_OS,
t4.user_network_type,
t17.NE as Top1_NE,
--t3.mostfee_cgisai,
--t3.mostfee_cell_name ,
t8.cgisai_cs1st,
t8.cell_name_cs1st,
t5.cgisai_ps1st,
t5.cell_name_ps1st,
t25.cgisai_sig1st,
t25.cell_name_sig1st,
--t6.site_name_pscsfee_1st,
t9.site_name_psTOP1,t9.traffic_pstop1,
t9.site_name_psTOP2,t9.traffic_pstop2,
t9.site_name_psTOP3,t9.traffic_pstop3,
t9.site_name_psTOP4,t9.traffic_pstop4,
t9.site_name_psTOP5,t9.traffic_pstop5,
t10.site_name_cs1st,
t26.site_name_sig1st,
--t14.LAYER2NAME as  LAYER2NAME_pscsfee_1st,
t15.LAYER2NAME as  LAYER2NAME_ps_1st,
t16.LAYER2NAME as  LAYER2NAME_cs_1st,
t27.LAYER2NAME as  LAYER2NAME_sig_1st,
t11.Total_Volume_Voice_m,
t11.MOC_Volume_Voice_m,
t11.MTC_Volume_Voice_m,
t11.MOC_3G_Volume_Voice_m,
t11.MTC_3G_Volume_Voice_m,
t11.MOC_2GVolume_Voice_m,
t11.MTC_2GVolume_Voice_m,
t11.MOC_Volume_Volte_m,
t11.MTC_Volume_Volte_m,
t11.send_SMS_count,
t11.receive_SMS_count,
--t12.MO_Call_Drop ,
--t12.MT_Call_Drop ,
--t12.MO_Call_Answer,
--t12.MT_Call_Answer,
--t12.Call_Attempt ,
--t12.Call_Failure,
--t12.Call_Answer,
--t12.Call_Drop ,
t13.total_traffic ,
--t13.happyhour_Traffic_Byte,
--t13.NonHappyhour_Traffic,
t13.total_5G_traffic,
t13.total_4G_traffic,
t13.total_3G_traffic,
t13.total_2G_traffic,
t13.Tiktok_traffic,
t13.Netflix_traffic,
t13.YouTube_traffic,
t13.WhatsApp_traffic,
t13.Instagram_traffic,
t13.Facebook_traffic,
t13.Appsflyer_traffic,
t13.Telegram_Messenger_traffic,
t13.Xvideos_traffic,
t13.Dstv_traffic,
t13.Pornhub_traffic,
-- t13.M_Pesa_traffic,
-- t13.My_safaricom_traffic,
t13.Zoom_traffic,
t13.Xbox_traffic,
t13.Opera_traffic,
t13.Streaming_prot_traffic,
t13.web_BROWSING_traffic,
t13.EMAIL_traffic,
t13.File_Access_traffic,
t13.Game_traffic,
t13.IM_traffic,
t13.VOIP_traffic,
t13.Stock_traffic,
t13.SNS_traffic,
t13.Navigation_traffic,
t13.Finance_traffic,
t13.Other_traffic,
t13.P2P_traffic,
t13.Usage_Duration_Data_s,
t13.streaming_l7_dw_goodput_full_mss,
t13.streaming_datatrans_dw_duration,
t13.streaming_l7_ul_goodput_full_mss,
t13.streaming_datatrans_ul_duration,
t13.streaming_L4_DW_THROUGHPUT,
t13.streaming_L4_UL_THROUGHPUT,
t13.streaming_Browsing_Download_Throughput_Mbps,
t13.streaming_ott_delay_times,
t13.streaming_ott_total_delay,
t13.streaming_ott_dl_duration,
t13.streaming_ott_dl_Trhoughput,
t13.streaming_throughput_den_s,
t13.streaming_throughput_mol_kb,
t13.streaming_delay_mol_ms,
t13.streaming_delay_den_time,
t13.USER_PROBE_UL_LOST_PKT,
t13.SERVER_PROBE_UL_LOST_PKT,
t13.SERVER_PROBE_DW_LOST_PKT,
t13.USER_PROBE_DW_LOST_PKT,
t13.TCP_UL_PACKAGES_WITHPL,
t13.TCP_DW_PACKAGES_WITHPL,
t13.AVG_UL_RTT,
t13.AVG_DW_RTT,
t13.UL_RTT_STAT_NUM,
t13.DW_RTT_STAT_NUM
--t19.simtype,
--t19.paidtype,
--t20.top1_4G_cgisai,
--t21.top1_3G_cgisai,
--t22.top1_cs_3G_cgisai,
--t23.top1_2G_cgisai,
--t24.top1_cs_2G_cgisai
from ps.samc_temp_marketing_total_user_${prevMonth} t1
left join nethouse.dim_terminal t2 on substr(t1.imei,1,8)=t2.tac
--left join ps.temp_marketing_user_mostpscsfee_cgisai_${prevMonth} t3 on t1.msisdn=t3.msisdn
left join ps.samc_temp_marketing_user_type_${prevMonth} t4 on t1.msisdn =t4.msisdn
left join ps.samc_temp_marketing_user_1stps_cgisai_${prevMonth} t5 on t1.msisdn=t5.msisdn
--left join ps.temp_marketing_user_mostpscsfee_site_name_${prevMonth} t6 on t1.msisdn=t6.msisdn
left join ps.samc_temp_marketing_user_1stcs_cgisai_${prevMonth} t8 on t1.msisdn=t8.msisdn
left join ps.samc_temp_marketing_user_psTOP5_site_name_${prevMonth} t9 on t1.msisdn=t9.msisdn
left join ps.samc_temp_marketing_user_1stcs_site_name_${prevMonth} t10 on t1.msisdn =t10.msisdn
left join ps.samc_temp_marketing_voice_moc_dur_${prevMonth} t11 on t1.msisdn=t11.msisdn
--left join ps.temp_marketing_voice_setup_${prevMonth} t12 on t1.msisdn=t12.msisdn
left join ps.samc_temp_marketing_traffic_${prevMonth} t13 on t1.msisdn=t13.msisdn
--left join ps.samc_temp_marketing_region2name_${prevMonth} t14 on t6.site_name_pscsfee_1st=t14.site_name
left join ps.samc_temp_marketing_region2name_${prevMonth} t15 on t9.site_name_psTOP1=t15.site_name
left join ps.samc_temp_marketing_region2name_${prevMonth} t16 on t10.site_name_cs1st=t16.site_name
left join ps.samc_temp_csps_tac_base_${prevMonth}_top1NE t17 on t1.msisdn=t17.msisdn
left join ps.samc_temp_marketing_user_1stsig_cgisai_${prevMonth} t25 on t1.msisdn=t25.msisdn
left join ps.samc_temp_marketing_user_1stsig_site_name_${prevMonth} t26 on t1.msisdn=t26.msisdn
left join ps.samc_temp_marketing_region2name_${prevMonth} t27 on t26.site_name_sig1st=t27.site_name;

" >$path3/P6.sql  && echo  "`date`  1. create P6.sql is done"
}

runfile_P6(){
$carbon  -f  $path3/P6.sql && echo  "`date`  1. run P6.sql is done"
sleep 3
}



#2.Based on imei monthly table基于imei 月表
# ========================================================

###############pM1

generate_file_pM1(){
echo "

------------------2.1.1-------基于IMIE生产pro表-------------------------------------------------------


-----2.1.2按照imei的支持的模式，取最高的一条(85.794 seconds)

drop table if exists ps.temp_marketing_total_ter_${prevMonth}; 
create table if not exists  ps.temp_marketing_total_ter_${prevMonth} as

SELECT msisdn, imei, imsi, TER_MODENAME
FROM (
    SELECT msisdn, imei, imsi, TER_MODENAME,
           ROW_NUMBER() OVER (PARTITION BY imei ORDER BY user_network_type DESC) AS rown
    FROM (
        SELECT msisdn, imei, imsi,
               CASE 
                   WHEN newrat IN (2) THEN '2G' 
                   WHEN newrat IN (1, 5) THEN '3G' 
                   WHEN newrat IN (6) THEN '4G' 
                   WHEN newrat IN (9) THEN '5G' 
                   ELSE '0G' 
               END AS user_network_type,
               CASE 
                   WHEN SUBSTR(TER_MODENAME,-2)='NR' THEN '5G' 
                   WHEN SUBSTR(TER_MODENAME,-3)='LTE' THEN '4G'
                   WHEN SUBSTR(TER_MODENAME,-2)='3G' THEN '3G'
                   ELSE '2G' 
               END AS TER_MODENAME
        FROM (
            SELECT msisdn, imei, imsi, csrat AS newrat 
            FROM cs.samc_temp_cdr_aiu_table_${prevMonth}_total 
            GROUP BY msisdn, imei, imsi, csrat
            
            UNION
            
            SELECT msisdn, imei, imsi, RAT AS newrat 
            FROM ps.samc_temp_tommy_msisdn_traffic_${prevMonth} 
            GROUP BY msisdn, imei, imsi, RAT UNION            
            SELECT msisdn, imei, imsi, RAT AS newrat 
            FROM ps.samc_session_csps_singal_plane_${prevMonth} 
            GROUP BY msisdn, imei, imsi, RAT			
        ) t1
        LEFT JOIN nethouse.dim_terminal t2 
        ON SUBSTR(t1.imei, 1, 8) = t2.tac
    ) a
) 
WHERE rown = 1;



-----------2.1.3----cS 通话时长和短信条数(26.996 seconds)

drop table if exists ps.temp_marketing_voice_moc_dur_${prevMonth}_ter;
create table if not exists  ps.temp_marketing_voice_moc_dur_${prevMonth}_ter as
select IMEI,
sum(case when flag in('CDR_AIU_MOC', 'CDR_AIU_MTC') then (sumCALLDURATION )/60 else 0 end) as Total_Volume_Voice_m,
sum(case when flag ='CDR_AIU_MOC' then (sumCALLDURATION )/60 else 0 end) as                   MOC_Volume_Voice_m,
sum(case when flag ='CDR_AIU_MTC' then (sumCALLDURATION )/60 else 0 end) as                   MTC_Volume_Voice_m,
sum(case when flag ='CDR_AIU_MOC' and csrat=1 then (sumCALLDURATION )/60 else 0 end) as       MOC_3G_Volume_Voice_m,
sum(case when flag ='CDR_AIU_MTC' and csrat=0 then (sumCALLDURATION )/60 else 0 end) as       MTC_2GVolume_Voice_m,
sum(case when flag ='CDR_IMS_MOC' then (sumCALLDURATION )/60 else 0 end) as                   MOC_Volume_Volte_m,
sum(case when flag ='CDR_IMS_MTC' then (sumCALLDURATION )/60 else 0 end) as                   MTC_Volume_Volte_m,
sum(case when flag ='TDR_AIU_MOSMS' then 1 else 0 end) as                                     send_SMS_count,
sum(case when flag ='TDR_AIU_MTSMS' then 1 else 0 end) as                                     receive_SMS_count
from cs.samc_temp_cdr_aiu_table_${prevMonth}_total
group by IMEI;

------------2.1.4---获取KPI指标----------------------(27.382 seconds)

drop table  if exists  ps.temp_marketing_traffic_${prevMonth}_ter;
create table if not exists  ps.temp_marketing_traffic_${prevMonth}_ter as
select IMEI,
sum(total_traffic) AS total_traffic,
sum(case when rat='9' then total_traffic else 0 end) as total_5G_traffic,
sum(case when rat='6' then total_traffic else 0 end) as total_4G_traffic,
sum(case when rat='1' then total_traffic else 0 end) as total_3G_traffic,
sum(case when rat='2'  then total_traffic else 0 end) as total_2G_traffic
from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}
group by IMEI;


--------2.1.4基于TOP1 NE站点流量识别常驻用户(含漫游用户)-(111.247 seconds)------------

drop table if exists ps.temp_csps_tac_base_${prevMonth}_top1NE_ter;
create table  if not exists  ps.temp_csps_tac_base_${prevMonth}_top1NE_ter as

with ps as (
    select IMEI, ne, sum(traffic) as traffic
    from (
        select IMEI, cgisai, total_traffic as traffic 
        from ps.samc_temp_tommy_msisdn_traffic_${prevMonth}
    ) a
    left join (
        select CGISAI as cgi_sai, SITE_NAME as ne 
        from nethouse.dim_loc_cgisai 
        group by CGISAI, SITE_NAME
    ) b on a.cgisai = b.cgi_sai
    group by IMEI, ne
    having sum(traffic) > 0
),

cs as (
    select IMEI, ne, sum(sumCALLDURATION) as sumCALLDURATION
    from (
        select IMEI, cgisai, sumCALLDURATION 
        from cs.samc_temp_cdr_aiu_table_${prevMonth}_total a
        where not exists (
            select IMEI 
            from ps b 
            where b.IMEI = a.IMEI
        )
    ) a
    left join (
        select CGISAI as cgi_sai, SITE_NAME as ne 
        from nethouse.dim_loc_cgisai 
        group by CGISAI, SITE_NAME
    ) b on a.cgisai = b.cgi_sai
    group by IMEI, ne
),

sig as (
    select IMEI, ne, sum(singal_cnt) as singal_cnt
    from (
        select IMEI, cgisai, singal_cnt 
        from ps.samc_temp_tommy_msisdn_singal_${prevMonth} a
        where not exists (
            select IMEI 
            from (select IMEI from cs union select IMEI from ps) b 
            where b.IMEI = a.IMEI
        )
    ) a
    left join (
        select CGISAI as cgi_sai, SITE_NAME as ne 
        from nethouse.dim_loc_cgisai 
        group by CGISAI, SITE_NAME
    ) b on a.cgisai = b.cgi_sai
    group by IMEI, ne
)

select IMEI, ne 
from (
    select IMEI, ne 
    from (
        select IMEI, ne, row_number() over (partition by IMEI order by traffic desc) as rowid 
        from ps
    ) where rowid = 1
    
    union
    
    select IMEI, ne 
    from (
        select IMEI, ne, row_number() over (partition by IMEI order by sumCALLDURATION desc) as rowid 
        from cs
    ) where rowid = 1
    
    union
    
    select IMEI, ne 
    from (
        select IMEI, ne, row_number() over (partition by IMEI order by singal_cnt desc) as rowid 
        from sig
    ) where rowid = 1
);


---------------2.2.1----------生成IMIE 的pro表---------------------
drop table if exists ps.samc_temp_marketing_${prevMonth}_profiling_imei;
create table if not exists  ps.samc_temp_marketing_${prevMonth}_profiling_imei as
select
'${prevMonth}' Data_Period,
t1.msisdn,
t1.imsi,t1.imei,
t1.TER_MODENAME Device_Capability,
t2.TER_TYPE_NAME_CHN Device_Type,
t2.TER_BRAND_NAME Device_Brand,
replace(t2.TER_MODEL_NAME,',','\;') Device_Model,
t2.TER_OS_TYPE_NAME Device_OS,
t11.Total_Volume_Voice_m,
t11.MOC_Volume_Voice_m,
t11.MTC_Volume_Voice_m,
t11.MOC_3G_Volume_Voice_m,
t11.MTC_2GVolume_Voice_m,
t11.send_SMS_count,
t11.receive_SMS_count,
t13.total_traffic ,
t13.total_5G_traffic,
t13.total_4G_traffic,
t13.total_3G_traffic,
t13.total_2G_traffic,
t18.NE as Top1_NE
from ps.temp_marketing_total_ter_${prevMonth}                               t1
left join nethouse.dim_terminal                                              t2 on substr(t1.imei,1,8)=t2.tac
left join ps.temp_marketing_voice_moc_dur_${prevMonth}_ter                            t11 on t1.imei=t11.imei
left join ps.temp_marketing_traffic_${prevMonth}_ter                                  t13 on t1.imei=t13.imei
left join ps.temp_csps_tac_base_${prevMonth}_top1NE_ter t18 on t1.imei=t18.imei
;
" >$path3/pM1.sql  && echo  "`date`  1. create pM1.sql is done"
}

runfile_pM1(){
$carbon  -f  $path3/pM1.sql && echo  "`date`  1. run pM1.sql is done"
sleep 3
}




##删除中间表

generate_file_PD1(){
echo "
drop table ps.temp_csps_tac_base_${prevMonth}_top1NE_ter;
drop table ps.samc_temp_csps_tac_base_${prevMonth}_top1ne             ;
drop table ps.samc_temp_marketing_rat_traffic_${prevMonth}            ;
drop table ps.samc_temp_marketing_region2name_${prevMonth}            ;
drop table ps.samc_temp_marketing_total_user_${prevMonth}             ;
drop table ps.samc_temp_marketing_traffic_${prevMonth}                ;
drop table ps.samc_temp_marketing_user_1stcs_cgisai_${prevMonth}      ;
drop table ps.samc_temp_marketing_user_1stcs_site_name_${prevMonth}   ;
drop table ps.samc_temp_marketing_user_1stps_cgisai_${prevMonth}      ;
drop table ps.samc_temp_marketing_user_1stsig_cgisai_${prevMonth}     ;
drop table ps.samc_temp_marketing_user_1stsig_site_name_${prevMonth}  ;
drop table ps.samc_temp_marketing_user_pstop5_site_name_${prevMonth}  ;
drop table ps.samc_temp_marketing_user_site_traffic_${prevMonth}      ;
drop table ps.samc_temp_marketing_user_type_${prevMonth}              ;
drop table ps.samc_temp_marketing_voice_moc_dur_${prevMonth}          ;
drop table ps.samc_temp_tommy_msisdn_app_${prevMonth}                 ;
drop table ps.samc_temp_tommy_msisdn_category_${prevMonth}            ;
drop table ps.samc_temp_tommy_msisdn_kpi_${prevMonth}                 ;
drop table ps.samc_temp_tommy_msisdn_singal_${prevMonth}              ;
drop table ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p1          ;
drop table ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p2          ;
drop table ps.samc_temp_tommy_msisdn_traffic_${prevMonth}_p3          ;
#drop table ps.temp_csps_tac_base_202409_top1ne_ter    ;
#drop table ps.temp_marketing_total_ter_202409         ;
#drop table ps.temp_marketing_traffic_202409_ter       ;
#drop table ps.temp_marketing_voice_moc_dur_202409_ter ;


" >$path3/PD1.sql  && echo  "`date`  1. create PD1.sql is done"
}

runfile_PD1(){
$carbon  -f  $path3/PD1.sql && echo  "`date`  14. run PD1.sql is done"
sleep 3
}



##生成所有文件
generate_file_P1
generate_file_P2
generate_file_P3
generate_file_P4
generate_file_P5
generate_file_P6
generate_file_pM1
generate_file_PD1

##执行所有文件
runfile_P1
runfile_P2
runfile_P3
runfile_P4
runfile_P5
runfile_P6
runfile_pM1
runfile_PD1



