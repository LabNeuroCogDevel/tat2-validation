#!/usr/bin/env Rscript
# 20261214WF - combine mask stats from ./zz_tsnrmask_r2p.bash

pacman::p_load(dplyr, tidyr)
d <-
    Sys.glob('tsnr/r2*_*_thres-3_coverage95bin.txt') |>
    readr::read_delim(delim="\t",id='fname', comment = "")

d.clean <- d |>
    transmute(
        ld8 = gsub("/.*/subjs/([^/]*)/.*",'\\1', name),
        metric = gsub(".*/(r2primeMap|r2sMap)_.*",'\\1', name),
        mask = gsub(".*(rac1|rac2|dtbz).*","\\1",fname),
        nzmean=NZMean_1, nzmed=`NZMed_1 `, nzcount=NZcount_1)
d.clean |> pivot_wider()
write.csv(d.clean, file="tsnr/r2p_tsnr-3_cov-95.csv")


## other data
pet.all <- read.csv('/eru/archive/luna/Phillips/mMR_PETDA/scripts/merged_data.csv')
pet <- pet.all |> transmute(ld8=paste0(lunaid,'_',vdate), age, sex, visit=as.factor(visitnum))

tat2 <-
    readr::read_delim('tsnr/tsnr_idv_stats.tsv', delim="\t", comment = "") |>
    transmute(
        ld8 = gsub(".*([0-9]{5}_[0-9]{8}).*", "\\1", name),
        mask = gsub(".*(rac1|rac2|dtbz).*", "\\1", name),
        tat2mean=`Mean_1  `, tat2nzcount=NZcount_1)

## combine
r2p_age <- left_join(d.clean, pet, by="ld8") |>
    left_join(tat2, by=c("ld8","mask")) |>
    mutate(lunaid=gsub('_.*','',ld8))

write.csv(r2p_age,'tsnr/r2p_tat2_tsnrMask_thres-3_cov-95.csv', quote=F,row.names=F)


## plot
pacman::p_load(ggplot2,cowplot)
plot_grid(
 plot_grid(
  ggplot(r2p_age) +
    aes(x=age, y=nzmed,group=paste(lunaid, mask), shape=mask) +
    geom_point(aes(color=visit)) +
    geom_line()+
    labs(title="R2' over age",
         x="Age", y="mask median R2'") +
    theme_bw()+theme(legend.position="inside", legend.justification = c("right","top")) ,
  ggplot(r2p_age) +
    aes(x=age, y=tat2mean,group=paste(lunaid, mask), shape=mask) +
    geom_point(aes(color=visit)) +
    geom_line()+
    labs(title="tat2 over age",
         x="Age", y="mask mean tat2'") +
    theme_bw()+theme(legend.position="none"),
  nrow=2),
 ggplot(r2p_age |> filter(nzmean<12)) +
    aes(x=nzmean, y=tat2mean, group=paste(lunaid, mask), shape=mask) +
    geom_point(aes(color=visit)) +
    geom_line(alpha=.4) +
    labs(title="R2' vs TAT2 within tsnr>3 & 95% group coverage",
         x="mask mean R2'", y="mask mean tat2") +
    theme_bw()+theme(legend.position="none"),
 ncol=2)

ggsave(file='r2p_tat2_tsnrmask.png', height=7, width=10)
