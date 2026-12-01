#include "llvm/IR/PassManager.h"
#include "llvm/Passes/PassPlugin.h"
#include "llvm/Passes/PassBuilder.h"
#include "llvm/Support/raw_ostream.h"
#include "llvm/Analysis/LoopInfo.h"
#include "llvm/IR/MDBuilder.h"
#include "llvm/IR/Constants.h"
#include "llvm/IR/Metadata.h"

using namespace llvm;

namespace {
  struct MyPass : public PassInfoMixin<MyPass> {
    PreservedAnalyses run(Function &F, FunctionAnalysisManager &FAM) {

      //using LoopInfo (LLVM's native tool) to detect loops
      LoopInfo &LI = FAM.getResult<LoopAnalysis>(F);

      //skipping functions without loops (keeps the std library functions out of the output)
      if (LI.empty())
        return PreservedAnalyses::all();

      //printing the fxn name
      outs() << "Visiting function: " << F.getName() << "\n";

      //Visiting every loop (nested ones too), but tagging only innermost ones (where LoopVectorize works)
      for (Loop *L : LI.getLoopsInPreorder()) {
        if (!L->isInnermost())
          continue;
        outs() << "Found the innermost loop in " << F.getName() << " with header: " << L->getHeader()->getName() << " (depth " << L->getLoopDepth() << ")\n";

        //Identifying the latch block
        BasicBlock *Latch = L->getLoopLatch();
        if (!Latch) {
          outs() << "No single latch found; skipping.\n";
          continue;
        }

        //Fetching the branch instruction at the end of the latch
        BranchInst *BI = dyn_cast<BranchInst>(Latch->getTerminator());
        if (!BI) {
          outs() << "Latch terminator is not a branch; skipping.\n";
          continue;
        }

        //Check existing metadata
        MDNode *ExistingMD = BI->getMetadata("llvm.loop");

        //Skip if it already has a vectorise directive (a programmer's pragma, or an earlier run of this pass)
        bool AlreadyHinted = false;
        if (ExistingMD) {
          for (unsigned i = 1; i < ExistingMD->getNumOperands(); i++) {
            if (auto *N = dyn_cast<MDNode>(ExistingMD->getOperand(i)))
              if (N->getNumOperands() > 0)
                if (auto *S = dyn_cast<MDString>(N->getOperand(0)))
                  if (S->getString().starts_with("llvm.loop.vectorize") || S->getString() == "llvm.loop.isvectorized")
                    AlreadyHinted = true;
          }
        }

        if (AlreadyHinted) {
          outs() << " Already has a vectorize directive; skipping\n";
          continue;
        }

        //Fetch the context
        LLVMContext &Ctx = F.getContext();

        //Building the vectorise hint
        MDString *HintName = MDString::get(Ctx, "llvm.loop.vectorize.enable");
        ConstantInt *TrueVal = ConstantInt::get(Type::getInt1Ty(Ctx), 1);
        ValueAsMetadata *TrueMD = ValueAsMetadata::get(TrueVal);
        MDNode *VectorizeHint = MDNode::get(Ctx, {HintName, TrueMD});


        //Copy it into an empty list
        SmallVector<Metadata *, 4> MDs;
        if (ExistingMD) {
          for (unsigned i = 1; i < ExistingMD->getNumOperands(); i++) { //we ignore the self-referencing node and just add 'mustprogress'
            MDs.push_back(ExistingMD->getOperand(i));
          }
        }
        MDs.push_back(VectorizeHint);

        //Create the actual metadata node
        MDNode *TempLoopID = MDNode::getTemporary(Ctx, {}).release();
        SmallVector<Metadata *, 4> AllOps;
        AllOps.push_back(TempLoopID);
        AllOps.append(MDs.begin(), MDs.end());
        MDNode *LoopID = MDNode::get(Ctx, AllOps);
        TempLoopID->replaceAllUsesWith(LoopID);
        MDNode::deleteTemporary(TempLoopID);

        //Attach the metadata node to the loop.
        BI->setMetadata("llvm.loop", LoopID);
        outs() << "Tagged.\n";
      }

      // //----- Metadata testing; Constructing an MDNode -----
      // LLVMContext &Ctx = F.getContext();

      // //Hint operands
      // MDString *HintName = MDString::get(Ctx, "llvm.loop.vectorize.enable");
      // ConstantInt *TrueVal = ConstantInt::get(Type::getInt1Ty(Ctx), 1);
      // ValueAsMetadata *TrueMD = ValueAsMetadata::get(TrueVal);

      // //Building the hint
      // MDNode *VectorizeHint = MDNode::get(Ctx, {HintName, TrueMD});

      // //Temporary node for self-referencing
      // MDNode *TempLoopID = MDNode::getTemporary(Ctx, {}).release();
      // MDNode *LoopID = MDNode::get(Ctx, {TempLoopID, VectorizeHint});
      // TempLoopID->replaceAllUsesWith(LoopID);
      // MDNode::deleteTemporary(TempLoopID);

      // //print
      // outs() << "Constructed LoopID node: ";
      // LoopID->print(outs());
      // outs() << "\n";
      // outs() << " Hint Node: ";
      // VectorizeHint->print(outs());
      // outs() << "\n";
      // // ----- Metadata testing ends. -----

      return PreservedAnalyses::none();
    }
  };
}

//registering the pass so 'opt' can find it by name
extern "C" LLVM_ATTRIBUTE_WEAK ::llvm::PassPluginLibraryInfo llvmGetPassPluginInfo() {
  return {
    LLVM_PLUGIN_API_VERSION, "MyPass", LLVM_VERSION_STRING, [](PassBuilder &PB) {
      //running the pass inside clang's normal -O2/-O3 pipeline, just before the loop vectoriser runs
      PB.registerVectorizerStartEPCallback([](FunctionPassManager &FPM, OptimizationLevel Level) {
        FPM.addPass(MyPass());
      });
      PB.registerPipelineParsingCallback([](StringRef Name, FunctionPassManager &FPM, ArrayRef<PassBuilder::PipelineElement>) {
        if (Name == "my-pass") {
          FPM.addPass(MyPass());
          return true;
        }
        return false;
      });
    }
  };
}
