#!/usr/bin/env Rscript
# 20261214WF - combine mask stats from ./zz_tsnrmask_r2p.bash

pacman::p_load(dplyr, tidyr)
d <-
    Sys.glob('tsnr/r2_mask*.txt') |>
    grep(pattern='r2_mask-(vent|rac)',value=T) |> # exclude CC. header is different
    readr::read_delim(delim="\t",id='fname', comment = "")

d.clean.long <- d |>
    transmute(
        ld8 = gsub("/.*/subjs/([^/]*)/.*",'\\1', name),
        metric = gsub(".*/(r2primeMap|r2sMap)_.*",'\\1', name)|>
                 gsub('Map|rime','',x=_),
        mask = gsub(".*(rac1|rac2|dtbz|vent3).*","\\1",fname),
        nzmean=NZMean_1, nzmed=`NZMed_1 `, nzcount=NZcount_1)
d.clean <- d.clean.long |>
    pivot_wider(id_cols = c('ld8','mask'), names_from='metric',values_from = c('nzmean','nzmed','nzcount'))
write.csv(d.clean, file="tsnr/r2_tsnr-3_cov-95.csv")


## other data
r2p_prev_dt <- read.table("/eru/archive/luna/Phillips/mMR_PETDA/scripts/r2pvox/r2primeMap_datatable.txt", header=T) |>
    transmute(ld8=stringr::str_extract(InputFile, "\\d{5}_\\d{8}"), inOrigDT=T)

pet.all <- read.csv('/eru/archive/luna/Phillips/mMR_PETDA/scripts/merged_data.csv')
pet <- pet.all |> transmute(ld8=paste0(lunaid,'_',vdate), age, sex, visit=as.factor(visitnum))

tat2 <-
    readr::read_delim('tsnr/tsnr_idv_stats.tsv', delim="\t", comment = "") |>
    transmute(
        ld8 = gsub(".*([0-9]{5}_[0-9]{8}).*", "\\1", name),
        mask = gsub(".*(rac1|rac2|dtbz).*", "\\1", name),
        mean_tat2=`Mean_1  `, tat2nzcount=NZcount_1)

## combine
r2p_age <- left_join(d.clean, pet, by="ld8") |>
    left_join(tat2, by=c("ld8","mask")) |>
    left_join(r2p_prev_dt, by=c("ld8")) |>
    mutate(lunaid=gsub('_.*','',ld8))

write.csv(r2p_age,'tsnr/r2_tat2_tsnrMask_thres-3_cov-95.csv', quote=F,row.names=F)


## plot
pacman::p_load(ggplot2,cowplot)
plot_grid(
 plot_grid(
  ggplot(r2p_age) +
    aes(x=age, y=nzmed_r2s,group=paste(lunaid, mask), shape=mask) +
    geom_point(aes(color=visit)) +
    geom_line()+
    labs(title="R2* over age",
         x="Age", y="mask median R2*") +
    theme_bw()+theme(legend.position="top", legend.justification = c("right","top")) ,
  ggplot(r2p_age|>filter(mean_tat2<80)) +
    aes(x=age, y=mean_tat2,group=paste(lunaid, mask), shape=mask) +
    geom_point(aes(color=visit)) +
    geom_line()+
    labs(title="tat2 over age",
         x="Age", y="mask mean tat2'") +
    theme_bw()+theme(legend.position="none"),
  nrow=2),
 ggplot(r2p_age |> filter(nzmean_r2s<21, mean_tat2 < 80)) +
    aes(x=nzmean_r2s, y=mean_tat2, group=paste(lunaid, mask), shape=mask) +
    geom_point(aes(color=visit)) +
    geom_line(alpha=.4) +
    labs(title="R2* vs TAT2 within tsnr>3 & 95% group coverage",
         x="mask mean R2*", y="mask mean tat2") +
    theme_bw()+theme(legend.position="none"),
 ncol=2)

ggsave(file='r2p_tat2_tsnrmask.png', height=7, width=10)

## by date. something weird
r2p_age_pltdata <- r2p_age |> filter(!is.na(age)) |>
    mutate(vdate=gsub('.*_','',ld8)|>lubridate::ymd(),
           agegrp=cut(age,breaks=c(min(age)-1,18,max(age)+1))) |>
    filter(mean_tat2 < 80)

ggplot(r2p_age_pltdata) +
  aes(x=vdate,
      y=mean_tat2) +
      #group=paste(lunaid, mask), shape=mask) +
  geom_violin(aes(fill=visit),alpha=.4) +
  geom_point(aes(color=age)) +
  #geom_smooth(method='gam',aes(group=visit), formula=y~s(x,k=3)) +
  labs(title="tat2 over date",
       x="Age", y="mask mean tat2") +
  theme_bw()+ facet_grid(mask*agegrp~.) # +theme(legend.position="inside")
