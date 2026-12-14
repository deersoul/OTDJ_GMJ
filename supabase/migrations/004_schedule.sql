-- UTC 19:15 and 07:15 = KST 04:15 and 16:15.
select cron.schedule('ontong-catalog-sync','15 7,19 * * *','select ontong.sync()');
