; ModuleID = 'results/ir/matxAdd2D_vectorized.ll'
source_filename = "matxAdd2D.cpp"
target datalayout = "e-m:o-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-n32:64-S128-Fn32"
target triple = "arm64-apple-macosx26.0.0"

; Function Attrs: mustprogress noinline nounwind ssp uwtable(sync)
define void @_Z10matrix_addPA1000_fS0_S0_(ptr noundef %A, ptr noundef %B, ptr noundef %C) #0 {
entry:
  %B3 = ptrtoint ptr %B to i64
  %A2 = ptrtoint ptr %A to i64
  %C1 = ptrtoint ptr %C to i64
  %0 = sub i64 %C1, %A2
  %1 = sub i64 %C1, %B3
  br label %iter.check

iter.check:                                       ; preds = %for.inc14, %entry
  %i.02 = phi i32 [ 0, %entry ], [ %inc15, %for.inc14 ]
  br i1 false, label %vec.epilog.scalar.ph, label %vector.memcheck

vector.memcheck:                                  ; preds = %iter.check
  %diff.check = icmp ult i64 %0, 64
  %diff.check4 = icmp ult i64 %1, 64
  %conflict.rdx = or i1 %diff.check, %diff.check4
  br i1 %conflict.rdx, label %vec.epilog.scalar.ph, label %vector.main.loop.iter.check

vector.main.loop.iter.check:                      ; preds = %vector.memcheck
  br i1 false, label %vec.epilog.ph, label %vector.ph

vector.ph:                                        ; preds = %vector.main.loop.iter.check
  %2 = sext i32 %i.02 to i64
  %3 = getelementptr inbounds [1000 x float], ptr %A, i64 %2
  %4 = sext i32 %i.02 to i64
  %5 = getelementptr inbounds [1000 x float], ptr %B, i64 %4
  %6 = sext i32 %i.02 to i64
  %7 = getelementptr inbounds [1000 x float], ptr %C, i64 %6
  br label %vector.body

vector.body:                                      ; preds = %vector.body, %vector.ph
  %index = phi i32 [ 0, %vector.ph ], [ %index.next, %vector.body ]
  %8 = sext i32 %index to i64
  %9 = getelementptr inbounds [1000 x float], ptr %3, i64 0, i64 %8
  %10 = getelementptr inbounds float, ptr %9, i32 0
  %11 = getelementptr inbounds float, ptr %9, i32 4
  %12 = getelementptr inbounds float, ptr %9, i32 8
  %13 = getelementptr inbounds float, ptr %9, i32 12
  %wide.load = load <4 x float>, ptr %10, align 4
  %wide.load5 = load <4 x float>, ptr %11, align 4
  %wide.load6 = load <4 x float>, ptr %12, align 4
  %wide.load7 = load <4 x float>, ptr %13, align 4
  %14 = sext i32 %index to i64
  %15 = getelementptr inbounds [1000 x float], ptr %5, i64 0, i64 %14
  %16 = getelementptr inbounds float, ptr %15, i32 0
  %17 = getelementptr inbounds float, ptr %15, i32 4
  %18 = getelementptr inbounds float, ptr %15, i32 8
  %19 = getelementptr inbounds float, ptr %15, i32 12
  %wide.load8 = load <4 x float>, ptr %16, align 4
  %wide.load9 = load <4 x float>, ptr %17, align 4
  %wide.load10 = load <4 x float>, ptr %18, align 4
  %wide.load11 = load <4 x float>, ptr %19, align 4
  %20 = fadd <4 x float> %wide.load, %wide.load8
  %21 = fadd <4 x float> %wide.load5, %wide.load9
  %22 = fadd <4 x float> %wide.load6, %wide.load10
  %23 = fadd <4 x float> %wide.load7, %wide.load11
  %24 = sext i32 %index to i64
  %25 = getelementptr inbounds [1000 x float], ptr %7, i64 0, i64 %24
  %26 = getelementptr inbounds float, ptr %25, i32 0
  %27 = getelementptr inbounds float, ptr %25, i32 4
  %28 = getelementptr inbounds float, ptr %25, i32 8
  %29 = getelementptr inbounds float, ptr %25, i32 12
  store <4 x float> %20, ptr %26, align 4
  store <4 x float> %21, ptr %27, align 4
  store <4 x float> %22, ptr %28, align 4
  store <4 x float> %23, ptr %29, align 4
  %index.next = add nuw i32 %index, 16
  %30 = icmp eq i32 %index.next, 992
  br i1 %30, label %middle.block, label %vector.body, !llvm.loop !6

middle.block:                                     ; preds = %vector.body
  br i1 false, label %for.end, label %vec.epilog.iter.check

vec.epilog.iter.check:                            ; preds = %middle.block
  br i1 false, label %vec.epilog.scalar.ph, label %vec.epilog.ph

vec.epilog.ph:                                    ; preds = %vec.epilog.iter.check, %vector.main.loop.iter.check
  %vec.epilog.resume.val = phi i32 [ 992, %vec.epilog.iter.check ], [ 0, %vector.main.loop.iter.check ]
  %31 = sext i32 %i.02 to i64
  %32 = getelementptr inbounds [1000 x float], ptr %A, i64 %31
  %33 = sext i32 %i.02 to i64
  %34 = getelementptr inbounds [1000 x float], ptr %B, i64 %33
  %35 = sext i32 %i.02 to i64
  %36 = getelementptr inbounds [1000 x float], ptr %C, i64 %35
  br label %vec.epilog.vector.body

vec.epilog.vector.body:                           ; preds = %vec.epilog.vector.body, %vec.epilog.ph
  %index12 = phi i32 [ %vec.epilog.resume.val, %vec.epilog.ph ], [ %index.next15, %vec.epilog.vector.body ]
  %37 = sext i32 %index12 to i64
  %38 = getelementptr inbounds [1000 x float], ptr %32, i64 0, i64 %37
  %39 = getelementptr inbounds float, ptr %38, i32 0
  %wide.load13 = load <4 x float>, ptr %39, align 4
  %40 = sext i32 %index12 to i64
  %41 = getelementptr inbounds [1000 x float], ptr %34, i64 0, i64 %40
  %42 = getelementptr inbounds float, ptr %41, i32 0
  %wide.load14 = load <4 x float>, ptr %42, align 4
  %43 = fadd <4 x float> %wide.load13, %wide.load14
  %44 = sext i32 %index12 to i64
  %45 = getelementptr inbounds [1000 x float], ptr %36, i64 0, i64 %44
  %46 = getelementptr inbounds float, ptr %45, i32 0
  store <4 x float> %43, ptr %46, align 4
  %index.next15 = add nuw i32 %index12, 4
  %47 = icmp eq i32 %index.next15, 1000
  br i1 %47, label %vec.epilog.middle.block, label %vec.epilog.vector.body, !llvm.loop !10

vec.epilog.middle.block:                          ; preds = %vec.epilog.vector.body
  br i1 true, label %for.end, label %vec.epilog.scalar.ph

vec.epilog.scalar.ph:                             ; preds = %vec.epilog.middle.block, %vec.epilog.iter.check, %vector.memcheck, %iter.check
  %bc.resume.val = phi i32 [ 1000, %vec.epilog.middle.block ], [ 992, %vec.epilog.iter.check ], [ 0, %vector.memcheck ], [ 0, %iter.check ]
  br label %for.body3

for.body3:                                        ; preds = %for.inc, %vec.epilog.scalar.ph
  %j.01 = phi i32 [ %bc.resume.val, %vec.epilog.scalar.ph ], [ %inc, %for.inc ]
  %idxprom = sext i32 %i.02 to i64
  %arrayidx = getelementptr inbounds [1000 x float], ptr %A, i64 %idxprom
  %idxprom4 = sext i32 %j.01 to i64
  %arrayidx5 = getelementptr inbounds [1000 x float], ptr %arrayidx, i64 0, i64 %idxprom4
  %48 = load float, ptr %arrayidx5, align 4
  %idxprom6 = sext i32 %i.02 to i64
  %arrayidx7 = getelementptr inbounds [1000 x float], ptr %B, i64 %idxprom6
  %idxprom8 = sext i32 %j.01 to i64
  %arrayidx9 = getelementptr inbounds [1000 x float], ptr %arrayidx7, i64 0, i64 %idxprom8
  %49 = load float, ptr %arrayidx9, align 4
  %add = fadd float %48, %49
  %idxprom10 = sext i32 %i.02 to i64
  %arrayidx11 = getelementptr inbounds [1000 x float], ptr %C, i64 %idxprom10
  %idxprom12 = sext i32 %j.01 to i64
  %arrayidx13 = getelementptr inbounds [1000 x float], ptr %arrayidx11, i64 0, i64 %idxprom12
  store float %add, ptr %arrayidx13, align 4
  br label %for.inc

for.inc:                                          ; preds = %for.body3
  %inc = add nsw i32 %j.01, 1
  %cmp2 = icmp slt i32 %inc, 1000
  br i1 %cmp2, label %for.body3, label %for.end, !llvm.loop !11

for.end:                                          ; preds = %for.inc, %vec.epilog.middle.block, %middle.block
  br label %for.inc14

for.inc14:                                        ; preds = %for.end
  %inc15 = add nsw i32 %i.02, 1
  %cmp = icmp slt i32 %inc15, 1000
  br i1 %cmp, label %iter.check, label %for.end16, !llvm.loop !12

for.end16:                                        ; preds = %for.inc14
  ret void
}

attributes #0 = { mustprogress noinline nounwind ssp uwtable(sync) "frame-pointer"="non-leaf" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "target-cpu"="apple-m1" "target-features"="+aes,+altnzcv,+ccdp,+ccidx,+ccpp,+complxnum,+crc,+dit,+dotprod,+flagm,+fp-armv8,+fp16fml,+fptoint,+fullfp16,+jsconv,+lse,+neon,+pauth,+perfmon,+predres,+ras,+rcpc,+rdm,+sb,+sha2,+sha3,+specrestrict,+ssbs,+v8.1a,+v8.2a,+v8.3a,+v8.4a,+v8a" }

!llvm.module.flags = !{!0, !1, !2, !3, !4}
!llvm.ident = !{!5}

!0 = !{i32 2, !"SDK Version", [2 x i32] [i32 26, i32 4]}
!1 = !{i32 1, !"wchar_size", i32 4}
!2 = !{i32 8, !"PIC Level", i32 2}
!3 = !{i32 7, !"uwtable", i32 1}
!4 = !{i32 7, !"frame-pointer", i32 1}
!5 = !{!"Homebrew clang version 21.1.4"}
!6 = distinct !{!6, !7, !8, !9}
!7 = !{!"llvm.loop.mustprogress"}
!8 = !{!"llvm.loop.isvectorized", i32 1}
!9 = !{!"llvm.loop.unroll.runtime.disable"}
!10 = distinct !{!10, !7, !8, !9}
!11 = distinct !{!11, !7, !8}
!12 = distinct !{!12, !7, !13}
!13 = !{!"llvm.loop.vectorize.enable", i1 true}
