import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/features/promptd/domain/promptd_resume.dart';
void main(){
 test('all players resume selection even with thirty or twenty seconds remaining',(){
  for(final seconds in [34,30,29,20,16,15,14,1,0,-1]) {
   for(final previousPlace in [0,1,2]) {
    expect(promptdPickingPlace(currentPlace:previousPlace,startFinished:true,
      pickEndsAt:DateTime.now().add(Duration(seconds:seconds))),2,
      reason:'Returning with $seconds seconds must not stay on the intro');
   }
  }
 });
 test('returning between rounds opens round introduction without restarting game intro',(){
  expect(promptdPickingPlace(currentPlace:0,startFinished:true,pickEndsAt:null),1);
  expect(promptdPickingPlace(currentPlace:1,startFinished:true,pickEndsAt:null),1);
  expect(promptdPickingPlace(currentPlace:2,startFinished:true,pickEndsAt:null),2);
 });
 test('fresh game keeps its initial introduction until it finishes',(){
  expect(promptdPickingPlace(currentPlace:0,startFinished:false,pickEndsAt:null),0);
 });
}
