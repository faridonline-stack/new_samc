##01 07 * * * sh /home/paas/tmp_basic_sdr/shell/samc_basic_daily_run_v2_0513.sh  >> /home/paas/tmp_basic_sdr/result/sdr_basic.log 2>&1
#!/bin/bash
##20240819：delay_mol_ms和delay_den_time类型从bigint改成double
##20240831：增加ps/cs信令面单据统计,增加检查结果输出
##20240910: 针对短信业务的sumCALLDURATION从空设置为短信次数，每条记录为1次
-rw------- 1 paas paas 34294 Jun 20 11:47 samc_basic_daily_run_v2_0513.sh
-rw------- 1 paas paas 47043 Jun 20 11:47 samc_profiling_imei_msisdn_v3_0513.sh

#mkdir /home/paas/tmp_basic_sdr
#mkdir /home/paas/tmp_basic_sdr/result/
#mkdir /home/paas/tmp_basic_sdr/shell/
#mkdir /home/paas/tmp_basic_sdr/sql/

##默认计算前一天数据,default to handle yesterday's data
iniNum=1
enddate=$(date -d ''$iniNum' days ago' +%Y%m%d)
#UTC +2 add 7200s
timezone=+7200
theID=$[$[$(date -d ''$iniNum' days ago' +%s)+(${timezone})]/86400]


#入参格式20240703 specify the exact date or yesterday
if [[ $1 != "" ]]; then
enddate=$1
theID=$[$[$(date -d ''$enddate' 0 days ago' +%s)+(${timezone})]/86400]
fi


source /opt/client/bigdata_env
kinit -kt /opt/client/keytab/ossuser.keytab ossuser
carbon="/opt/client/Fiber/bin/fiber-beeline Carbon_Query_XDR"
#carbon="/opt/client/Fiber/bin/fiber-beeline ossuserCarbon_Query_XDR"

path1=/home/paas/tmp_basic_sdr/result/
path2=/home/paas/tmp_basic_sdr/shell/
path3=/home/paas/tmp_basic_sdr/sql/

startdate=$enddate
startdateutc=$theID
month=${startdate:0:6}

echo "startdate=$startdate; startdateutc=$startdateutc; month=$month  value inital is done"

# 1.tmp_sdr_ps
# ========================================================

#!/bin/bash
##可以批量跑多天数据
#n=1
# today=$(date +%Y%m%d)
# enddate=$(date -d "$today -1 day" +%Y%m%d)
# startdate=$(date -d "$today -$n day" +%Y%m%d)

generate_file_other(){
echo "
drop table if exists ps.tmp_ufdr_other_$startdateutc;
create table  ps.tmp_ufdr_other_$startdateutc as
select from_unixtime(begin_time, 'yyyy/MM/dd') as daytime,'OTHER' as tabletype,MSISDN,IMSI,imei,rat,record_type,prot_category,prot_type
,concat(mcc,mnc,lac,ci,sac,eci) as cgisai,ran_ne_id,app_id,probeid
,sum(coalesce(L4_UL_THROUGHPUT,0)+coalesce(L4_DW_THROUGHPUT,0)) as traffic
,sum(coalesce(L4_UL_THROUGHPUT,0)) L4_UL_THROUGHPUT
,sum(coalesce(L4_DW_THROUGHPUT,0)) L4_DW_THROUGHPUT
,sum(l7_ul_goodput_full_mss) as l7_ul_goodput_full_mss
,sum(l7_dw_goodput_full_mss) as l7_dw_goodput_full_mss
,sum(datatrans_ul_duration)/1000000 as datatrans_ul_duration
,sum(datatrans_dw_duration)/1000000 as datatrans_dw_duration
,sum(USER_PROBE_UL_LOST_PKT) as USER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_UL_LOST_PKT) as SERVER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_DW_LOST_PKT) as SERVER_PROBE_DW_LOST_PKT
,sum(USER_PROBE_DW_LOST_PKT) as USER_PROBE_DW_LOST_PKT
,sum(TCP_UL_PACKAGES_WITHPL) as TCP_UL_PACKAGES_WITHPL
,sum(TCP_DW_PACKAGES_WITHPL) as TCP_DW_PACKAGES_WITHPL
,sum(AVG_UL_RTT*UL_RTT_STAT_NUM)/sum(UL_RTT_STAT_NUM) as AVG_UL_RTT
,sum(AVG_DW_RTT*DW_RTT_STAT_NUM)/sum(DW_RTT_STAT_NUM) as AVG_DW_RTT
,sum(UL_RTT_STAT_NUM) as UL_RTT_STAT_NUM
,sum(DW_RTT_STAT_NUM) as DW_RTT_STAT_NUM,ROAM_DIRECTION
,sum(end_time - begin_time) as duration
,0 as ott_dl_Trhoughput,0 as ott_dl_duration,0 as ott_total_delay,0 as ott_delay_times
,'' as throughput_mol_kb, '' as throughput_den_s
,'' as delay_mol_ms,'' as delay_den_time
from  ps.detail_ufdr_other_$startdateutc
group by from_unixtime(begin_time, 'yyyy/MM/dd') ,'OTHER',msisdn,imsi,imei,rat,record_type,prot_category,prot_type,concat(mcc,mnc,lac,ci,sac,eci),ran_ne_id,app_id,probeid,ROAM_DIRECTION    ;
" >$path3/tmp_ufdr_other.sql  && echo  "`date`  1. create tmp_ufdr_other.sql is done"
}

generate_file_web(){
echo "
drop table if exists ps.tmp_ufdr_HTTP_BROWSING_$startdateutc;
create table  ps.tmp_ufdr_HTTP_BROWSING_$startdateutc as
select from_unixtime(begin_time, 'yyyy/MM/dd') as daytime,'BROWSING' as tabletype,MSISDN,IMSI,imei,rat,record_type,prot_category,prot_type
,concat(mcc,mnc,lac,ci,sac,eci) as cgisai,ran_ne_id,app_id,probeid
,sum(coalesce(L4_UL_THROUGHPUT,0)+coalesce(L4_DW_THROUGHPUT,0)) as traffic
,sum(coalesce(L4_UL_THROUGHPUT,0)) L4_UL_THROUGHPUT
,sum(coalesce(L4_DW_THROUGHPUT,0)) L4_DW_THROUGHPUT
,sum(l7_ul_goodput_full_mss) as l7_ul_goodput_full_mss
,sum(l7_dl_goodput_full_mss) as l7_dw_goodput_full_mss
,sum(datatrans_ul_duration)/1000000 as datatrans_ul_duration
,sum(datatrans_dw_duration)/1000000 as datatrans_dw_duration
,sum(USER_PROBE_UL_LOST_PKT) as USER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_UL_LOST_PKT) as SERVER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_DW_LOST_PKT) as SERVER_PROBE_DW_LOST_PKT
,sum(USER_PROBE_DW_LOST_PKT) as USER_PROBE_DW_LOST_PKT
,sum(TCP_UL_PACKAGES_WITHPL) as TCP_UL_PACKAGES_WITHPL
,sum(TCP_DW_PACKAGES_WITHPL) as TCP_DW_PACKAGES_WITHPL
,sum(AVG_UL_RTT*UL_RTT_STAT_NUM)/sum(UL_RTT_STAT_NUM) as AVG_UL_RTT
,sum(AVG_DW_RTT*DW_RTT_STAT_NUM)/sum(DW_RTT_STAT_NUM) as AVG_DW_RTT
,sum(UL_RTT_STAT_NUM) as UL_RTT_STAT_NUM
,sum(DW_RTT_STAT_NUM) as DW_RTT_STAT_NUM,ROAM_DIRECTION
,sum(end_time - begin_time) as duration
,sum(case when (get_fst_flag=0 or encrypted_model_flag=1) then pagesize else 0 end) as ott_dl_Trhoughput
,sum(case when (get_fst_flag=0 or encrypted_model_flag=1) then datatrans_dW_duration else 0 end) as ott_dl_duration
,sum(case when (get_fst_flag=0 or encrypted_model_flag=1) then page_sr_delay else 0 end ) as ott_total_delay
,sum(case when (get_fst_flag=0 or encrypted_model_flag=1) then 1 else 0 end ) as ott_delay_times
,sum(CASE WHEN (GET_FST_FLAG=0 or SERVICE_ENCRYPED_FLAG =1 ) and PAGESIZE>= 50*1024 and SERVICE_VALID_FLAG = 1 THEN PAGESIZE ELSE 0 END)*8/1024 as throughput_mol_kb
,sum(CASE WHEN (GET_FST_FLAG=0 or SERVICE_ENCRYPED_FLAG =1 ) and PAGESIZE>= 50*1024  and SERVICE_VALID_FLAG = 1  THEN DATATRANS_DW_DURATION else 0 end)/1000 as throughput_den_s
,Sum(CASE WHEN  (GET_FST_FLAG=0  or SERVICE_ENCRYPED_FLAG =1)  AND PAGESIZE>= 50*1024 AND SERVICE_VALID_FLAG = 1 THEN PAGE_SR_DELAY ELSE 0 END) as delay_mol_ms
,Sum(CASE WHEN (GET_FST_FLAG=0  or SERVICE_ENCRYPED_FLAG =1) AND PAGESIZE>= 50*1024 AND SERVICE_VALID_FLAG = 1 THEN 1 ELSE 0 END) as delay_den_time
from  ps.detail_ufdr_HTTP_BROWSING_$startdateutc group by from_unixtime(begin_time, 'yyyy/MM/dd'),'BROWSING',msisdn,imsi,imei,rat,record_type,prot_category,prot_type,concat(mcc,mnc,lac,ci,sac,eci),ran_ne_id,app_id,probeid,ROAM_DIRECTION  ;
" >$path3/tmp_ufdr_web.sql  && echo  "`date`  1. create tmp_ufdr_web.sql is done"
}

generate_file_email(){
echo "
drop table if exists ps.tmp_ufdr_EMAIL_$startdateutc;
create table  ps.tmp_ufdr_EMAIL_$startdateutc as
select from_unixtime(begin_time, 'yyyy/MM/dd') as daytime,'EMAIL' as tabletype,MSISDN,IMSI,imei,rat,2 as record_type,prot_category,prot_type
,concat(mcc,mnc,lac,ci,sac,eci) as cgisai,ran_ne_id,app_id,probeid
,sum(coalesce(L4_UL_THROUGHPUT,0)+coalesce(L4_DW_THROUGHPUT,0)) as traffic
,sum(coalesce(L4_UL_THROUGHPUT,0)) L4_UL_THROUGHPUT
,sum(coalesce(L4_DW_THROUGHPUT,0)) L4_DW_THROUGHPUT
,sum(l7_ul_goodput_full_mss) as l7_ul_goodput_full_mss
,sum(l7_dw_goodput_full_mss) as l7_dw_goodput_full_mss
,sum(datatrans_ul_duration)/1000000 as datatrans_ul_duration
,sum(datatrans_dw_duration)/1000000 as datatrans_dw_duration
,sum(USER_PROBE_UL_LOST_PKT) as USER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_UL_LOST_PKT) as SERVER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_DW_LOST_PKT) as SERVER_PROBE_DW_LOST_PKT
,sum(USER_PROBE_DW_LOST_PKT) as USER_PROBE_DW_LOST_PKT
,sum(TCP_UL_PACKAGES_WITHPL) as TCP_UL_PACKAGES_WITHPL
,sum(TCP_DW_PACKAGES_WITHPL) as TCP_DW_PACKAGES_WITHPL
,sum(AVG_UL_RTT*UL_RTT_STAT_NUM)/sum(UL_RTT_STAT_NUM) as AVG_UL_RTT
,sum(AVG_DW_RTT*DW_RTT_STAT_NUM)/sum(DW_RTT_STAT_NUM) as AVG_DW_RTT
,sum(UL_RTT_STAT_NUM) as UL_RTT_STAT_NUM
,sum(DW_RTT_STAT_NUM) as DW_RTT_STAT_NUM,ROAM_DIRECTION
,sum(end_time - begin_time) as duration
,0 as ott_dl_Trhoughput,0 as ott_dl_duration,0 as ott_total_delay,0 as ott_delay_times
,'' as throughput_mol_kb, '' as throughput_den_s
,'' as delay_mol_ms,'' as delay_den_time
from  ps.detail_ufdr_EMAIL_$startdateutc group by from_unixtime(begin_time, 'yyyy/MM/dd'),'EMAIL',msisdn,imsi,imei,rat,2,prot_category,prot_type,concat(mcc,mnc,lac,ci,sac,eci),ran_ne_id,app_id,probeid,ROAM_DIRECTION  ;
" >$path3/tmp_ufdr_email.sql  && echo  "`date`  1. create tmp_ufdr_email.sql is done"
}

generate_file_ftp(){
echo "
drop table if exists ps.tmp_ufdr_FTP_$startdateutc;
create table  ps.tmp_ufdr_FTP_$startdateutc as
select from_unixtime(begin_time, 'yyyy/MM/dd') as daytime,'FTP' as tabletype,MSISDN,IMSI,imei,rat,7 as record_type,prot_category,prot_type
,concat(mcc,mnc,lac,ci,sac,eci) as cgisai,ran_ne_id,app_id,probeid
,sum(coalesce(L4_UL_THROUGHPUT,0)+coalesce(L4_DW_THROUGHPUT,0)) as traffic
,sum(coalesce(L4_UL_THROUGHPUT,0)) L4_UL_THROUGHPUT
,sum(coalesce(L4_DW_THROUGHPUT,0)) L4_DW_THROUGHPUT
,sum(l7_ul_goodput_full_mss) as l7_ul_goodput_full_mss
,sum(l7_dl_goodput_full_mss) as l7_dw_goodput_full_mss
,sum(datatrans_ul_duration)/1000000 as datatrans_ul_duration
,sum(datatrans_dw_duration)/1000000 as datatrans_dw_duration
,sum(USER_PROBE_UL_LOST_PKT) as USER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_UL_LOST_PKT) as SERVER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_DW_LOST_PKT) as SERVER_PROBE_DW_LOST_PKT
,sum(USER_PROBE_DW_LOST_PKT) as USER_PROBE_DW_LOST_PKT
,sum(TCP_UL_PACKAGES_WITHPL) as TCP_UL_PACKAGES_WITHPL
,sum(TCP_DW_PACKAGES_WITHPL) as TCP_DW_PACKAGES_WITHPL
,sum(AVG_UL_RTT*UL_RTT_STAT_NUM)/sum(UL_RTT_STAT_NUM) as AVG_UL_RTT
,sum(AVG_DW_RTT*DW_RTT_STAT_NUM)/sum(DW_RTT_STAT_NUM) as AVG_DW_RTT
,sum(UL_RTT_STAT_NUM) as UL_RTT_STAT_NUM
,sum(DW_RTT_STAT_NUM) as DW_RTT_STAT_NUM,ROAM_DIRECTION
,sum(end_time - begin_time) as duration
,0 as ott_dl_Trhoughput,0 as ott_dl_duration,0 as ott_total_delay,0 as ott_delay_times
,'' as throughput_mol_kb, '' as throughput_den_s
,'' as delay_mol_ms,'' as delay_den_time
from  ps.detail_ufdr_FTP_$startdateutc group by from_unixtime(begin_time, 'yyyy/MM/dd'),'FTP',msisdn,imsi,imei,rat,7,prot_category,prot_type,concat(mcc,mnc,lac,ci,sac,eci),ran_ne_id,app_id,probeid,ROAM_DIRECTION  ;
" >$path3/tmp_ufdr_ftp.sql  && echo  "`date`  1. create tmp_ufdr_ftp.sql is done"
}

generate_file_streaming(){
echo "
drop table if exists ps.tmp_ufdr_STREAMING_$startdateutc;
create table  ps.tmp_ufdr_STREAMING_$startdateutc as
select from_unixtime(begin_time, 'yyyy/MM/dd') as daytime,'STREAMING' as tabletype,MSISDN,IMSI,imei,rat,
case when (record_type=14 and video_data_rate>1750) then 301 else record_type end as record_type,prot_category,prot_type
,concat(mcc,mnc,lac,ci,sac,eci) as cgisai,ran_ne_id,app_id,probeid
,sum(coalesce(L4_UL_THROUGHPUT,0)+coalesce(L4_DW_THROUGHPUT,0)) as traffic
,sum(coalesce(L4_UL_THROUGHPUT,0)) L4_UL_THROUGHPUT
,sum(coalesce(L4_DW_THROUGHPUT,0)) L4_DW_THROUGHPUT
,sum(l7_ul_goodput_full_mss) as l7_ul_goodput_full_mss
,sum(l7_dl_goodput_full_mss) as l7_dw_goodput_full_mss
,sum(datatrans_ul_duration)/1000000 as datatrans_ul_duration
,sum(datatrans_dl_duration)/1000000 as datatrans_dw_duration
,sum(USER_PROBE_UL_LOST_PKT) as USER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_UL_LOST_PKT) as SERVER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_DW_LOST_PKT) as SERVER_PROBE_DW_LOST_PKT
,sum(USER_PROBE_DW_LOST_PKT) as USER_PROBE_DW_LOST_PKT
,sum(TCP_UL_PACKAGES_WITHPL) as TCP_UL_PACKAGES_WITHPL
,sum(TCP_DW_PACKAGES_WITHPL) as TCP_DW_PACKAGES_WITHPL
,sum(AVG_UL_RTT*UL_RTT_STAT_NUM)/sum(UL_RTT_STAT_NUM) as AVG_UL_RTT
,sum(AVG_DW_RTT*DW_RTT_STAT_NUM)/sum(DW_RTT_STAT_NUM) as AVG_DW_RTT
,sum(UL_RTT_STAT_NUM) as UL_RTT_STAT_NUM
,sum(DW_RTT_STAT_NUM) as DW_RTT_STAT_NUM,ROAM_DIRECTION
,sum(end_time - begin_time) as duration
,sum(case when flag<>0 then streaming_dw_packets else 0 end) as ott_dl_Trhoughput
,sum(case when flag<>0 then streaming_download_delay else 0 end) as ott_dl_duration
,sum(case when (flag<>0 and video_start_flag=0) then video_start_delay-video_start_idle_delay else 0 end ) as ott_total_delay
,sum(case when (flag<>0 and video_start_flag=0) then 1 else 0 end) as ott_delay_times
,sum(CASE WHEN (((PLAY_STATE in (1,0))or ENCRYPTED_MODEL_FLAG =1) and STREAMING_DW_PACKETS >=2*1024*1024) THEN STREAMING_DW_PACKETS else 0 end)*8/1024 as throughput_mol_kb
,sum(CASE WHEN ((((PLAY_STATE = 0) OR (PLAY_STATE = 1)) or ENCRYPTED_MODEL_FLAG =1 ))and STREAMING_DW_PACKETS >=2*1024*1024 THEN (STREAMING_DOWNLOAD_DELAY) else 0 end)/1000 as throughput_den_s
,sum(case when VIDEO_START_FLAG=0 then (VIDEO_START_DELAY - VIDEO_START_IDLE_DELAY) else 0 end ) as delay_mol_ms
,sum(case when VIDEO_START_FLAG=0 then 1 else 0 end) as delay_den_time
from  ps.detail_ufdr_STREAMING_$startdateutc group by from_unixtime(begin_time, 'yyyy/MM/dd'),'STREAMING',msisdn,imsi,imei,rat,case when (record_type=14 and video_data_rate>1750) then 301 else record_type end,prot_category,prot_type,concat(mcc,mnc,lac,ci,sac,eci),ran_ne_id,app_id,probeid,ROAM_DIRECTION  ;
" >$path3/tmp_ufdr_streaming.sql  && echo  "`date`  1. create tmp_ufdr_streaming.sql is done"
}


##IM & VoIP & FileTransfer 文件共享下载速率
generate_file_fileaccess(){
echo "
drop table if exists ps.tmp_ufdr_fileaccess_$startdateutc;
create table  ps.tmp_ufdr_fileaccess_$startdateutc as
select from_unixtime(begin_time, 'yyyy/MM/dd') as daytime,'FILEACCESS' as tabletype,MSISDN,IMSI,imei,rat,record_type,prot_category,prot_type
,concat(mcc,mnc,lac,ci,sac,eci) as cgisai,ran_ne_id,app_id,probeid
,sum(coalesce(L4_UL_THROUGHPUT,0)+coalesce(L4_DW_THROUGHPUT,0)) as traffic
,sum(coalesce(L4_UL_THROUGHPUT,0)) L4_UL_THROUGHPUT
,sum(coalesce(L4_DW_THROUGHPUT,0)) L4_DW_THROUGHPUT
,sum(l7_ul_goodput_full_mss) as l7_ul_goodput_full_mss
,sum(l7_dw_goodput_full_mss) as l7_dw_goodput_full_mss
,sum(datatrans_ul_duration)/1000000 as datatrans_ul_duration
,sum(datatrans_dw_duration)/1000000 as datatrans_dw_duration
,sum(USER_PROBE_UL_LOST_PKT) as USER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_UL_LOST_PKT) as SERVER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_DW_LOST_PKT) as SERVER_PROBE_DW_LOST_PKT
,sum(USER_PROBE_DW_LOST_PKT) as USER_PROBE_DW_LOST_PKT
,sum(TCP_UL_PACKAGES_WITHPL) as TCP_UL_PACKAGES_WITHPL
,sum(TCP_DW_PACKAGES_WITHPL) as TCP_DW_PACKAGES_WITHPL
,sum(AVG_UL_RTT*UL_RTT_STAT_NUM)/sum(UL_RTT_STAT_NUM) as AVG_UL_RTT
,sum(AVG_DW_RTT*DW_RTT_STAT_NUM)/sum(DW_RTT_STAT_NUM) as AVG_DW_RTT
,sum(UL_RTT_STAT_NUM) as UL_RTT_STAT_NUM
,sum(DW_RTT_STAT_NUM) as DW_RTT_STAT_NUM,ROAM_DIRECTION
,sum(end_time - begin_time) as duration
,0 as ott_dl_Trhoughput,0 as ott_dl_duration,sum(file_req_rsp_delay) as ott_total_delay,count(*) as ott_delay_times
,sum(case when (SERVICE_VALID_FLAG=1 AND RECORD_TYPE in (10,11,15) AND (L4_DW_THROUGHPUT / 1024 >= 10)) THEN     L7_DW_GOODPUT_FULL_MSS ELSE 0 END)*8/1024 as throughput_mol_kb
,sum(case when(SERVICE_VALID_FLAG=1 AND RECORD_TYPE in (10,11,15) AND (L4_DW_THROUGHPUT/1024 >= 10)) THEN DATATRANS_DW_DURATION/1000/1000 ELSE 0 END)/1000 as throughput_den_s
,sum(case when (SERVICE_VALID_FLAG=1 AND RECORD_TYPE in (10,11,15) AND (L4_UL_THROUGHPUT / 1024 >= 5)) THEN L7_UL_GOODPUT_FULL_MSS ELSE 0 END)*8/1024 as delay_mol_ms
,sum(case when (SERVICE_VALID_FLAG=1 AND RECORD_TYPE in (10,11,15) AND (L4_UL_THROUGHPUT / 1024 >= 5)) THEN DATATRANS_UL_DURATION/1000/1000 ELSE 0 END)/1000 as delay_den_time
from  ps.detail_ufdr_fileaccess_$startdateutc group by from_unixtime(begin_time, 'yyyy/MM/dd'),'FILEACCESS',msisdn,imsi,imei,probeid,ran_ne_id,app_id,rat,record_type,prot_category,prot_type,concat(mcc,mnc,lac,ci,sac,eci),ROAM_DIRECTION  ;
" >$path3/tmp_ufdr_fileaccess.sql  && echo  "`date`  1. create tmp_ufdr_fileaccess.sql is done"
}

##IM 交互时延
generate_file_im(){
echo "
drop table if exists  ps.tmp_ufdr_IM_$startdateutc;
create table  ps.tmp_ufdr_IM_$startdateutc as
select from_unixtime(begin_time, 'yyyy/MM/dd') as daytime,'IM' as tabletype,MSISDN,IMSI,imei,rat,record_type,prot_category,prot_type
,concat(mcc,mnc,lac,ci,sac,eci) as cgisai,ran_ne_id,app_id,probeid
,sum(coalesce(L4_UL_THROUGHPUT,0)+coalesce(L4_DW_THROUGHPUT,0)) as traffic
,sum(coalesce(L4_UL_THROUGHPUT,0)) L4_UL_THROUGHPUT
,sum(coalesce(L4_DW_THROUGHPUT,0)) L4_DW_THROUGHPUT
,sum(l7_ul_goodput_full_mss) as l7_ul_goodput_full_mss
,sum(l7_dw_goodput_full_mss) as l7_dw_goodput_full_mss
,sum(datatrans_ul_duration)/1000000 as datatrans_ul_duration
,sum(datatrans_dw_duration)/1000000 as datatrans_dw_duration
,sum(USER_PROBE_UL_LOST_PKT) as USER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_UL_LOST_PKT) as SERVER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_DW_LOST_PKT) as SERVER_PROBE_DW_LOST_PKT
,sum(USER_PROBE_DW_LOST_PKT) as USER_PROBE_DW_LOST_PKT
,sum(TCP_UL_PACKAGES_WITHPL) as TCP_UL_PACKAGES_WITHPL
,sum(TCP_DW_PACKAGES_WITHPL) as TCP_DW_PACKAGES_WITHPL
,sum(AVG_UL_RTT*UL_RTT_STAT_NUM)/sum(UL_RTT_STAT_NUM) as AVG_UL_RTT
,sum(AVG_DW_RTT*DW_RTT_STAT_NUM)/sum(DW_RTT_STAT_NUM) as AVG_DW_RTT
,sum(UL_RTT_STAT_NUM) as UL_RTT_STAT_NUM
,sum(DW_RTT_STAT_NUM) as DW_RTT_STAT_NUM,ROAM_DIRECTION
,sum(end_time - begin_time) as duration
,0 as ott_dl_Trhoughput,0 as ott_dl_duration,sum(Interactive_delay) as ott_total_delay,sum(interactive_num) as ott_delay_times
,'' as throughput_mol_kb, '' as throughput_den_s
,sum(case when(SERVICE_VALID_FLAG=1 AND RECORD_TYPE = 8 AND INTERACTIVE_NUM > 0) THEN INTERACTIVE_DELAY ELSE 0 END) as delay_mol_ms
,sum(case when(SERVICE_VALID_FLAG=1 AND RECORD_TYPE = 8 AND INTERACTIVE_NUM > 0) THEN INTERACTIVE_NUM ELSE 0 END) as delay_den_time
from  ps.detail_ufdr_IM_$startdateutc group by from_unixtime(begin_time, 'yyyy/MM/dd'),'IM',msisdn,imsi,imei,probeid,ran_ne_id,app_id,rat,record_type,prot_category,prot_type,concat(mcc,mnc,lac,ci,sac,eci),ROAM_DIRECTION ;
" >$path3/tmp_ufdr_im.sql  && echo  "`date`  1. create tmp_ufdr_im.sql is done"
}

##VoIP(Voice)上行速率、VoIP(Voice)下行速率
generate_file_voip(){
echo "
drop table if exists ps.tmp_ufdr_Voip_$startdateutc;
create table ps.tmp_ufdr_Voip_$startdateutc as
select from_unixtime(begin_time, 'yyyy/MM/dd') as daytime,
'VOIP' as tabletype,
MSISDN,IMSI,imei,rat,record_type,prot_category,prot_type
,concat(mcc,mnc,lac,ci,sac,eci) as cgisai,ran_ne_id,app_id,probeid
,sum(coalesce(L4_UL_THROUGHPUT,0)+coalesce(L4_DW_THROUGHPUT,0)) as traffic
,sum(coalesce(L4_UL_THROUGHPUT,0)) L4_UL_THROUGHPUT
,sum(coalesce(L4_DW_THROUGHPUT,0)) L4_DW_THROUGHPUT
,sum(l7_ul_goodput_full_mss) as l7_ul_goodput_full_mss
,sum(l7_dw_goodput_full_mss) as l7_dw_goodput_full_mss
,sum(datatrans_ul_duration)/1000000 as datatrans_ul_duration
,sum(datatrans_dw_duration)/1000000 as datatrans_dw_duration
,sum(USER_PROBE_UL_LOST_PKT) as USER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_UL_LOST_PKT) as SERVER_PROBE_UL_LOST_PKT
,sum(SERVER_PROBE_DW_LOST_PKT) as SERVER_PROBE_DW_LOST_PKT
,sum(USER_PROBE_DW_LOST_PKT) as USER_PROBE_DW_LOST_PKT
,sum(TCP_UL_PACKAGES_WITHPL) as TCP_UL_PACKAGES_WITHPL
,sum(TCP_DW_PACKAGES_WITHPL) as TCP_DW_PACKAGES_WITHPL
,sum(AVG_UL_RTT*UL_RTT_STAT_NUM)/sum(UL_RTT_STAT_NUM) as AVG_UL_RTT
,sum(AVG_DW_RTT*DW_RTT_STAT_NUM)/sum(DW_RTT_STAT_NUM) as AVG_DW_RTT
,sum(UL_RTT_STAT_NUM) as UL_RTT_STAT_NUM
,sum(DW_RTT_STAT_NUM) as DW_RTT_STAT_NUM,ROAM_DIRECTION
,sum(end_time - begin_time) as duration
,0 as ott_dl_Trhoughput,0 as ott_dl_duration,0 as ott_total_delay,0 as ott_delay_times
,sum(case when(SERVICE_VALID_FLAG=1 AND RECORD_TYPE = 12 AND L4_TYPE = 1 AND (L4_UL_THROUGHPUT / 1024 >= 5)) THEN L7_UL_GOODPUT_FULL_MSS ELSE 0 END)* 8 / 1024 as throughput_mol_kb
,sum(case when(SERVICE_VALID_FLAG=1 AND RECORD_TYPE = 12 AND L4_TYPE = 1 AND (L4_UL_THROUGHPUT / 1024 >= 5)) THEN DATATRANS_UL_DURATION/1000/1000 ELSE 0 END)/1000 as throughput_den_s
,sum(case when(SERVICE_VALID_FLAG=1 AND RECORD_TYPE = 12 AND L4_TYPE = 1 AND (L4_DW_THROUGHPUT / 1024 >= 10 )) THEN L7_DW_GOODPUT_FULL_MSS ELSE 0 END)* 8 / 1024 as delay_mol_ms
,sum(case when(SERVICE_VALID_FLAG=1 AND RECORD_TYPE = 12 AND L4_TYPE = 1 AND (L4_DW_THROUGHPUT / 1024 >= 10 )) THEN DATATRANS_DW_DURATION/1000/1000 ELSE 0 END)/1000 as delay_den_time
from  ps.detail_ufdr_Voip_$startdateutc group by from_unixtime(begin_time, 'yyyy/MM/dd'),'VOIP',msisdn,imsi,imei,probeid,ran_ne_id,app_id,rat,record_type,prot_category,prot_type,concat(mcc,mnc,lac,ci,sac,eci),ROAM_DIRECTION ;
" >$path3/tmp_ufdr_voip.sql  && echo  "`date`  1. create tmp_ufdr_voip.sql is done"
}

generate_file_pstable(){
echo "
create table if not exists ps.samc_Session_PS_User_Plane_${month}(
daytime string
,tabletype string
,MSISDN string
,IMSI string
,imei string
,rat int
,record_type int
,prot_category int
,prot_type int
,cgisai string
,ran_ne_id bigint
,app_id int
,probeid bigint
,traffic bigint
,L4_UL_THROUGHPUT bigint
,L4_DW_THROUGHPUT bigint
,l7_ul_goodput_full_mss bigint
,l7_dw_goodput_full_mss bigint
,datatrans_ul_duration double
,datatrans_dw_duration double
,USER_PROBE_UL_LOST_PKT bigint
,SERVER_PROBE_UL_LOST_PKT bigint
,SERVER_PROBE_DW_LOST_PKT bigint
,USER_PROBE_DW_LOST_PKT bigint
,TCP_UL_PACKAGES_WITHPL bigint
,TCP_DW_PACKAGES_WITHPL bigint
,AVG_UL_RTT double
,AVG_DW_RTT double
,UL_RTT_STAT_NUM bigint
,DW_RTT_STAT_NUM bigint
,ROAM_DIRECTION int
,duration bigint
,ott_dl_Trhoughput bigint
,ott_dl_duration bigint
,ott_total_delay bigint
,ott_delay_times bigint
,throughput_mol_kb double
,throughput_den_s double
,delay_mol_ms double
,delay_den_time double
)
PARTITIONED BY (dt string)
STORED BY 'carbondata'
;

insert overwrite table ps.samc_Session_PS_User_Plane_${month} PARTITION(dt='${startdate}')
select daytime,tabletype,MSISDN,IMSI,imei,rat,record_type,prot_category,prot_type,cgisai,ran_ne_id,app_id,probeid,traffic,L4_UL_THROUGHPUT,L4_DW_THROUGHPUT
,l7_ul_goodput_full_mss,l7_dw_goodput_full_mss,datatrans_ul_duration,datatrans_dw_duration,USER_PROBE_UL_LOST_PKT,SERVER_PROBE_UL_LOST_PKT,SERVER_PROBE_DW_LOST_PKT
,USER_PROBE_DW_LOST_PKT,TCP_UL_PACKAGES_WITHPL,TCP_DW_PACKAGES_WITHPL,AVG_UL_RTT,AVG_DW_RTT,UL_RTT_STAT_NUM,DW_RTT_STAT_NUM,ROAM_DIRECTION,duration
,ott_dl_Trhoughput,ott_dl_duration,ott_total_delay,ott_delay_times,throughput_mol_kb,throughput_den_s,delay_mol_ms,delay_den_time
from (
select * from  ps.tmp_ufdr_other_$startdateutc union all
select * from  ps.tmp_ufdr_HTTP_BROWSING_$startdateutc  union all
select * from  ps.tmp_ufdr_EMAIL_$startdateutc  union all
select * from  ps.tmp_ufdr_FTP_$startdateutc  union all
select * from  ps.tmp_ufdr_STREAMING_$startdateutc union all
select * from  ps.tmp_ufdr_fileaccess_$startdateutc  union all
select * from  ps.tmp_ufdr_IM_$startdateutc   union all
select * from  ps.tmp_ufdr_Voip_$startdateutc
) t  ;


drop table if exists ps.tmp_ufdr_other_$startdateutc;
drop table if exists ps.tmp_ufdr_HTTP_BROWSING_$startdateutc;
drop table if exists ps.tmp_ufdr_EMAIL_$startdateutc;
drop table if exists ps.tmp_ufdr_FTP_$startdateutc;
drop table if exists ps.tmp_ufdr_STREAMING_$startdateutc;
drop table if exists ps.tmp_ufdr_fileaccess_$startdateutc;
drop table if exists ps.tmp_ufdr_IM_$startdateutc;
drop table if exists ps.tmp_ufdr_Voip_$startdateutc;

" >$path3/tmp_ufdr_pstable.sql  && echo  "`date`  1. create tmp_ufdr_pstable.sql is done"
}



runfile_ufdr_other(){
$carbon  -f  $path3/tmp_ufdr_other.sql && echo  "`date`  1. run tmp_ufdr_other.sql is done"
sleep 3
}
runfile_ufdr_web(){
$carbon  -f  $path3/tmp_ufdr_web.sql && echo  "`date`  2. run tmp_ufdr_web.sql is done"
sleep 3
}

runfile_ufdr_email(){
$carbon  -f  $path3/tmp_ufdr_email.sql && echo  "`date`  3. run tmp_ufdr_email.sql is done"
sleep 3
}

runfile_ufdr_ftp(){
$carbon  -f  $path3/tmp_ufdr_ftp.sql && echo  "`date`  4. run tmp_ufdr_ftp.sql is done"
sleep 3
}

runfile_ufdr_streaming(){
$carbon  -f  $path3/tmp_ufdr_streaming.sql && echo  "`date`  5. run tmp_ufdr_streaming.sql is done"
sleep 3
}

runfile_ufdr_fileaccess(){
$carbon  -f  $path3/tmp_ufdr_fileaccess.sql && echo  "`date`  6. run tmp_ufdr_fileaccess.sql is done"
sleep 3
}

runfile_ufdr_im(){
$carbon  -f  $path3/tmp_ufdr_im.sql && echo  "`date`  7. run tmp_ufdr_im.sql is done"
sleep 3
}

runfile_ufdr_voip(){
$carbon  -f  $path3/tmp_ufdr_voip.sql  && echo  "`date`  8. run tmp_ufdr_voip.sql is done"
sleep 3
}

runfile_ufdr_pstable(){
$carbon  -f  $path3/tmp_ufdr_pstable.sql && echo  "`date`  9. run tmp_ufdr_pstable.sql is done"
sleep 3
}


# 2.tmp_sdr_cs
# ========================================================

generate_file_cs(){
echo "
  drop table if exists cs.CDR_AIU_table_${startdate};
  create table  cs.CDR_AIU_table_${startdate} as
 select daytime,flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVTYPE,cgisai,sum(sumCALLDURATION) as sumCALLDURATION,probeid,ACCESS_TYPE as csrat from (
      select from_unixtime(starttime, 'yyyy/MM/dd')  as daytime,'CDR_AIU_MOC' as flag,CALLERNO as MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,CALLEDNO as OPPNUMBER,SRVTYPE,concat(MCC,MNC,FirstLAC,FirstCI) as cgisai,  sum(CALLDURATION) as sumCALLDURATION,probeid,ACCESS_TYPE
      from  cs.CDR_AIU_MOC_${startdateutc} group by from_unixtime(starttime, 'yyyy/MM/dd') , 'CDR_AIU_MOC',CALLERNO,IMSI,IMEI,HOMEMCC,HOMEMNC,CALLEDNO,SRVTYPE,concat(MCC,MNC,FirstLAC,FirstCI),ACCESS_TYPE,probeid
  ) cs group by daytime,flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVTYPE,cgisai,ACCESS_TYPE,probeid;

insert into  cs.CDR_AIU_table_${startdate}
select daytime,flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVTYPE,cgisai,sum(sumCALLDURATION) as sumCALLDURATION,probeid,ACCESS_TYPE as csrat from (
select from_unixtime(starttime, 'yyyy/MM/dd')  as daytime,'CDR_AIU_MTC' as flag,CALLEDNO as MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,CALLERNO as OPPNUMBER,SRVTYPE,concat(MCC,MNC,FirstLAC,FirstCI) as cgisai,  sum(CALLDURATION) as  sumCALLDURATION,probeid,ACCESS_TYPE
from  cs.CDR_AIU_MTC_${startdateutc} group by from_unixtime(starttime, 'yyyy/MM/dd') ,'CDR_AIU_MTC',CALLERNO,IMSI,IMEI,HOMEMCC,HOMEMNC,CALLEDNO,SRVTYPE,concat(MCC,MNC,FirstLAC,FirstCI),ACCESS_TYPE,probeid
) cs group by daytime,flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVTYPE,cgisai,ACCESS_TYPE,probeid;
" >$path3/cs_cdr_aiu.sql  && echo  "`date`  1. create cs_cdr_aiu.sql is done"
}
##sumCALLDURATION代表短信次数
generate_file_sms(){
echo "
insert into  cs.CDR_AIU_table_${startdate}
select daytime,flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVTYPE,cgisai,sum(sumCALLDURATION) as sumCALLDURATION,probeid,ACCESS_TYPE as csrat from (
 select from_unixtime(starttime, 'yyyy/MM/dd')  as daytime,'TDR_AIU_MOSMS' as flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVSTAT as SRVTYPE,concat(MCC,MNC,FirstLAC,FirstCI) as cgisai,  1 as sumCALLDURATION,probeid,ACCESS_TYPE
 from  cs.TDR_AIU_MOSMS_${startdateutc} group by from_unixtime(starttime, 'yyyy/MM/dd') ,'TDR_AIU_MOSMS',MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVSTAT,concat(MCC,MNC,FirstLAC,FirstCI),ACCESS_TYPE,probeid
) cs group by daytime,flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVTYPE,cgisai,ACCESS_TYPE,probeid;


insert into  cs.CDR_AIU_table_${startdate}
select daytime,flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVTYPE,cgisai,sum(sumCALLDURATION) as sumCALLDURATION,probeid,ACCESS_TYPE as csrat from (
select from_unixtime(starttime, 'yyyy/MM/dd')  as daytime,'TDR_AIU_MTSMS' as flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVSTAT as SRVTYPE,concat(MCC, MNC,FirstLAC,FirstCI) as cgisai,probeid,ACCESS_TYPE,  1 as sumCALLDURATION
from  cs.TDR_AIU_MTSMS_${startdateutc} group by from_unixtime(starttime, 'yyyy/MM/dd') ,'TDR_AIU_MTSMS',MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVSTAT,concat(MCC,MNC,FirstLAC,FirstCI),ACCESS_TYPE,probeid ) cs group by daytime,flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVTYPE,cgisai,ACCESS_TYPE,probeid;

" >$path3/cs_aiu_sms.sql  && echo  "`date`  1. create cs_aiu_sms.sql is done"
}

generate_file_volte(){
echo "
insert into cs.CDR_AIU_table_${startdate}
SELECT daytime, flag, MSISDN, IMSI, IMEI, HOMEMCC, HOMEMNC, OPPNUMBER, SRVTYPE, cgisai, sum(sumCALLDURATION) AS sumCALLDURATION, probeid, csrat
FROM (
    SELECT from_unixtime(STARTTIME, 'yyyy/MM/dd') AS daytime, 'CDR_IMS_MOC' AS flag, IMPU_TEL_URI AS MSISDN, IMPI_TEL_URI AS IMSI, IMEI, HOMEMCC, HOMEMNC, called_party_address AS OPPNUMBER, SERVICE_TYPE AS SRVTYPE, last_lte_ecgi AS cgisai, sum(CALL_DURATION) AS sumCALLDURATION, '' AS probeid, 6 AS csrat
    FROM (
        (
            SELECT REFID, STARTTIME, IMPU_TEL_URI, IMPI_TEL_URI, IMEI, HOMEMCC, HOMEMNC, called_party_address, SERVICE_TYPE, last_lte_ecgi
            FROM cs.CDR_IMS_MO_CALL_LEG_SIP_${startdateutc}
            WHERE SERVICE_TYPE = 0
                AND P_CSCF_ID IS NOT NULL
                AND ACCESS_TYPE IN (1, 2, 43)
            ) a LEFT JOIN (
            SELECT REFID, CALL_DURATION
            FROM cs.CDR_IMS_INF_CALL_SIP_${startdateutc}
            WHERE SOURCE_NE_TYPE = 4
                AND INTERFACE NOT IN (101)
            )b  ON a.REFID = b.REFID
        )
    GROUP BY from_unixtime(starttime, 'yyyy/MM/dd'), 'CDR_IMS_MOC', IMPU_TEL_URI, IMPI_TEL_URI, IMEI, HOMEMCC, HOMEMNC, CALLED_PARTY_ADDRESS, SERVICE_TYPE, last_lte_ecgi, probeid
    ) movolte
GROUP BY daytime, flag, MSISDN, IMSI, IMEI, HOMEMCC, HOMEMNC, OPPNUMBER, SRVTYPE, cgisai, csrat, probeid;

insert into  cs.CDR_AIU_table_${startdate}
SELECT daytime, flag, MSISDN, IMSI, IMEI, HOMEMCC, HOMEMNC, OPPNUMBER, SRVTYPE, cgisai, sum(sumCALLDURATION) AS sumCALLDURATION, probeid, csrat
FROM (
    SELECT from_unixtime(STARTTIME, 'yyyy/MM/dd') AS daytime, 'CDR_IMS_MTC' AS flag, IMPU_TEL_URI AS MSISDN, IMPI_TEL_URI AS IMSI, IMEI, HOMEMCC, HOMEMNC, called_party_address AS OPPNUMBER, SERVICE_TYPE AS SRVTYPE, last_lte_ecgi AS cgisai, sum(CALL_DURATION) AS sumCALLDURATION, '' AS probeid, 6 AS csrat
    FROM (
        (
            SELECT REFID, STARTTIME, IMPU_TEL_URI, IMPI_TEL_URI, IMEI, HOMEMCC, HOMEMNC, called_party_address, SERVICE_TYPE, last_lte_ecgi
            FROM cs.CDR_IMS_MT_CALL_LEG_SIP_${startdateutc}
            WHERE SERVICE_TYPE = 0
                AND P_CSCF_ID IS NOT NULL
                AND ACCESS_TYPE IN (1, 2, 43)
            ) a LEFT JOIN (
            SELECT REFID, CALL_DURATION
            FROM cs.CDR_IMS_INF_CALL_SIP_${startdateutc}
            WHERE DEST_NE_TYPE = 4
            ) b ON a.REFID = b.REFID
        )
    GROUP BY from_unixtime(starttime, 'yyyy/MM/dd'), 'CDR_IMS_MTC', IMPU_TEL_URI, IMPI_TEL_URI, IMEI, HOMEMCC, HOMEMNC, CALLED_PARTY_ADDRESS, SERVICE_TYPE, last_lte_ecgi, probeid
    ) movolte
GROUP BY daytime, flag, MSISDN, IMSI, IMEI, HOMEMCC, HOMEMNC, OPPNUMBER, SRVTYPE, cgisai, csrat, probeid;

" >$path3/cs_ims_volte.sql  && echo  "`date`  1. create cs_ims_volte.sql is done"
}

generate_file_cstable(){
echo "
create table if not exists cs.samc_cdr_aiu_table_${month}(
daytime         string
,flag            string
,MSISDN          string
,IMSI            string
,IMEI            string
,HOMEMCC         string
,HOMEMNC         string
,OPPNUMBER       string
,SRVTYPE         int   
,cgisai          string
,sumCALLDURATION double
,probeid         bigint
,csrat           int   
)
PARTITIONED BY (dt string)
STORED BY 'carbondata'
;

insert overwrite table cs.samc_cdr_aiu_table_${month} PARTITION(dt='${startdate}')
select daytime,flag,MSISDN,IMSI,IMEI,HOMEMCC,HOMEMNC,OPPNUMBER,SRVTYPE,cgisai,sumCALLDURATION,probeid,csrat
from cs.CDR_AIU_table_${startdate}
;

drop table  cs.CDR_AIU_table_${startdate};

" >$path3/cs_cstable.sql  && echo  "`date`  1. create tmp_ufdr_cstable.sql is done"
}

runfile_cs_cdr_aiu(){
$carbon  -f  $path3/cs_cdr_aiu.sql && echo  "`date`  10. run cs_cdr_aiu.sql is done"
sleep 3
}

runfile_cs_aiu_sms(){
$carbon  -f  $path3/cs_aiu_sms.sql && echo  "`date`  11. run cs_aiu_sms.sql is done"
sleep 3
}

runfile_cs_ims_volte(){
$carbon  -f  $path3/cs_ims_volte.sql  && echo  "`date`  12. run cs_ims_volte.sql is done"
sleep 3
}

runfile_cs_cstable(){
$carbon  -f  $path3/cs_cstable.sql && echo  "`date`  13. run cs_cstable.sql is done"
sleep 3
}



generate_file_csps_singal(){
echo "
create table if not exists ps.samc_session_csps_singal_plane_${month}(
 tabletype string
,msisdn string
,imei string
,imsi string
,cgisai string
,rat int
,xdr_cnt bigint
)
PARTITIONED BY (dt string)
STORED BY 'carbondata'
;


insert overwrite table ps.samc_session_csps_singal_plane_${month} PARTITION(dt='${startdate}')
select 's1mme' as type,msisdn,imei,imsi,sai_cgi_ecgi as cgisai,rat,count(1) as xdr_cnt from ps.detail_cdr_s1mme_${startdateutc} where msisdn!='' and msisdn is not null group by 1,2,3,4,5,6 union all
select 'gbiups' as type,msisdn,imei,imsi,sai_cgi_ecgi as cgisai,rat,count(1) as xdr_cnt from ps.detail_cdr_gbiups_${startdateutc} where msisdn!='' and msisdn is not null group by 1,2,3,4,5,6 union all
select 'aiumm' as type,msisdn,imei,imsi,concat(mcc,mnc,lac,ci) cgisai,case when access_type=0 then 2 when access_type=1 then 1 end as rat,count(1) as xdr_cnt from cs.tdr_aiu_mm_${startdateutc} where msisdn!='' and msisdn is not null group by 1,2,3,4,5,6
;

" >$path3/csps_singal.sql  && echo  "`date`  1. create csps_singal.sql is done"
}

runfile_csps_singal(){
$carbon  -f  $path3/csps_singal.sql && echo  "`date`  14. run csps_singal.sql is done"
sleep 3
}

Result_checking(){

data_file=${path1}/samc_Session_PS_User_Plane_${month}.csv
sqlcmd="
select dt,count(1) as cnt,round(sum(traffic)/1024/1024/1024,2) as traffic_gb
from ps.samc_Session_PS_User_Plane_${month}
group by dt 
order by dt
"
$carbon  --showHeader=true --outputformat=csv2 -e "${sqlcmd}" > ${data_file} 
#sed -i '1,5d' ${data_file} 

data_file=${path1}/samc_cdr_aiu_table_${month}.csv
sqlcmd="
select dt,count(1) as cnt,round(sum(sumCALLDURATION)/3600,2) as callduration_Erl
from cs.samc_cdr_aiu_table_${month}
group by dt 
order by dt
"
$carbon  --showHeader=true --outputformat=csv2 -e "${sqlcmd}" > ${data_file} 
#sed -i '1,5d' ${data_file} 

data_file=${path1}/samc_session_csps_singal_plane_${month}.csv
sqlcmd="
select dt,count(1) as cnt,sum(xdr_cnt) as total_xdr_cnt
from ps.samc_session_csps_singal_plane_${month}
group by dt 
order by dt
"
$carbon  --showHeader=true --outputformat=csv2 -e "${sqlcmd}" > ${data_file} 
#sed -i '1,5d' ${data_file} 

}


##生成所有文件
generate_file_other
generate_file_web
generate_file_email
generate_file_ftp
generate_file_streaming
generate_file_fileaccess
generate_file_im
generate_file_voip
generate_file_pstable
generate_file_cs
generate_file_sms
generate_file_volte
generate_file_cstable
generate_file_csps_singal

##执行cs文件
runfile_cs_cdr_aiu
runfile_cs_aiu_sms
runfile_cs_ims_volte
runfile_cs_cstable

##执行csps_singal文件
runfile_csps_singal

##执行ps文件
runfile_ufdr_other
runfile_ufdr_web
runfile_ufdr_email
runfile_ufdr_ftp
runfile_ufdr_streaming
runfile_ufdr_fileaccess
runfile_ufdr_im
runfile_ufdr_voip
runfile_ufdr_pstable

##run checking
Result_checking