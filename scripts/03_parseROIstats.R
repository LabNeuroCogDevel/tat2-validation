#!/usr/bin/env Rscript
# combine ../stats/atlas-roistats.tsv and ../stats/run_info.tsv
# into ../stats/CaudPutPalAccVentCC.csv
# output of ./02_maskave.bash
# like
#   id,run,fname,roinum,label,NZMean,NZcount,NZSigma,volume_norm_3dROIstats,time_norm_3dcalc,nvox,.concat_nvol,nvolx_nocen,expr
#   10195_20160317,pet1,_ref-CC_time-mean_vol-mean_censor-fd0.3_calc-default_scale-1000nvox_tat2,17,Right Putamen,0.883459,514,0.078938,nzmean,nzmean,1097,244,320,(x/m)*1000/1097

## load packages. install first if missing
if(!'pacman' %in% installed.packages()) install.packages('pacman')
suppressPackageStartupMessages({pacman::p_load(dplyr, tidyr, readr)})

# 3droistat used _1 as roi value. but we'll set to distinct value for parsing
read_tsnr <- function(fname, roival) {
  read_tsv('../stats/atlas-tsnr*.tsv', show_col_types = FALSE) |>
  rename_with(\(x) gsub('_1',paste0('_',roivalue)))
}

## read data
roistats <- read_tsv('../stats/atlas-roistats.tsv', show_col_types = FALSE)
roistats_tsnrrac <- rbind(read_tsnr('../stats/atlas-rac1_thres-3_coverage95bin.nii.gz.tsv', 1111),
                          read_tsnr('../stats/atlas-rac1_thres-3_coverage95bin.nii.gz.tsv', 2222))
roistats_long <- roistats |>
  rbind(roistats_tsnrrac) |>
  select(-matches('^\\.')) |> # remove ...1 and ...2 (sub brik weirdness from 3dROIStats)
  rename_with(\(x) gsub(' ','',x)) |> # 20261221 - added NZMed. 3dROIStats (afni bug?) adds a space to the end
  filter(!grepl('inv.bak|^name$',name)) |> # remove accidental nested back dir, remove redundant header
                                           # (too many files, multile ROIStats via xargs)
  pivot_longer(cols=matches('_\\d+$'), names_to="measure") |>
  mutate(name=gsub('../output/|.nii.gz_0\\[.*\\]$','',name)) |>
  separate(name,c("id","run","fname"),sep="/") |>
  separate(measure,c("measure","roinum"))

### roinum to label lookup
# 1 and 2 set by 3dcalc in ../atlases/Makefile '1*v*step(v-c) + 2*c + h'
labs <- read.table('../atlases/HarOx-thr50-CaudPutPalAcc_labels.tsv',sep="\t",col.names=c("roinum","label")) |>
        rbind(c(1,"ventricles"),
              c(2,"CC"),
              c(1111, "tsnrrac1"),
              c(2222, "tsnrrac2"))
roistats_long_lab <- roistats_long |> merge(labs, by="roinum") 

## resampe to semi wide -- one row per roi+run pair (NZMean,NZsigma, and NZ voxel count)
roistats_per_roi <- roistats_long_lab |> pivot_wider(names_from=measure,values_from=value)

file_info <- read.table('../stats/run_info.tsv',header=T) |>
 mutate(filename=gsub('../output/|.log.json$','',filename)) |>
 separate(filename,c("id","run","fname"),sep="/")
roistats_info <- merge(roistats_per_roi, file_info, by=c("id","run","fname"))

cat("# writting ", nrow(roistats_info), "rows\n")
write.csv(roistats_info, file='../stats/CaudPutPalAccVentCCtSNR.csv', row.names=F, quote=F)

