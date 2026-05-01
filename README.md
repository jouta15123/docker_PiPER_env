# docker-PiPer-env

## 0. 2026-05-01 修正メモ
Ubuntu 20.04 / ROS Noetic 環境を現在の apt repository 状況でもビルドできるように、Dockerfile と起動スクリプトを調整した。

主な変更点:
- ROS の apt key 登録を `apt-key adv` から keyring + `signed-by` 方式に変更。
- RealSense は Intel 公式 apt repository を直接使わず、ROS Noetic の `ros-noetic-librealsense2` / `ros-noetic-realsense2-camera` / `ros-noetic-realsense2-description` を使う形に変更。
- `python-openssl` を Ubuntu 20.04 向けの `python3-openssl` に変更。
- `libsdl-dev` を `libsdl1.2-dev` に変更し、`universe` repository を有効化。
- Noetic/Focal で見つからず build を止めやすい `ros-noetic-cv-camera*` と `ros-noetic-object-recognition*` を削除。
- CAN 用の `ethtool` / `iproute2` / `can-utils` を `apt-get` で入れるように統一。
- `run.sh` はコンテナ内ユーザーを `/home/rllab` に統一し、ホストのリポジトリ全体を `/home/rllab/docker_PiPER_env_ver2` に mount するように変更。
- SSH/headless 環境でも確認できるように、`piper_description` の display launch に `use_gui` / `use_rviz` 引数を追加。

RealSense の注意:
- 現在の構成では ROS wrapper を優先し、`librealsense2-utils` や `librealsense2-dev` を Intel repo から直接入れていない。
- `realsense-viewer` や librealsense C++ 直接開発が必要になった場合は、コンテナ内または別ブランチで追加検証する。

## 1. Preriminay
手順1: Dockerfileおよびrun.sh内で定義されている`USR_NAME`変数を任意のユーザー名で設定
<Dockerfile>
```ruby:Dockerfile
ARG USR_NAME=<任意のユーザー名>
```
<run.sh>
```ruby:run.sh
export USR_NAME=<任意のユーザー名>
```

手順2. dockerのコンテナをビルドする。
```
sh build.sh
```

手順3: run.shを実行し、イメージを立ち上げる。
```
sh run.sh
```

dockerイメージが起動すれば、初回設定は完了!

## 2. 1台だけロボットをロボットを動かすとき
### 2.1 準備
手順1: PiPERの電源を入れ、PCとUSB接続を行う。


手順2: run.shを実行し、イメージを立ち上げる。
```
sh run.sh
```

手順3: PiPERのSDKをダウンロード＆ROSをCmake (以下のオリジナルコマンドを実施。詳細はDockerfileのalias部分を参照)
```
set_sdk
```
現在の Dockerfile では `piper_sdk` は build 時に `pip3 install piper_sdk` で導入済み。まずは以下で確認・ビルドする。
```
python3 -c "import piper_sdk; print('piper_sdk ok')"
cd ~/docker_PiPER_env_ver2/double_PiPER
catkin_make
source devel/setup.bash
```
`set_sdk` は、`piper_sdk` を GitHub の `1_0_0_beta` branch から clone して入れ直したい場合に使う。

手順4: PiPERのUSB接続(CAN)を認識しているか確認する。
```
sudo ethtool -i can0 | grep bus
```
※ロボット増やすごとにcanの番号が`can0, can1,...`と増えていく。コマンドを実行すると、`1-2:1.0`のようなポート番号が出力

手順5: USB接続が認識できたら、以下のコマンドでCANをアクティブ化。
```
bash can_activate.sh can0 1000000 "USBポート番号"
```
※コマンド最後のUSBポート番号は手順4で確認したものを使う

<補足>
CANの状態を確認/操作するのに便利なコマンドを以下に記載

CANの状態を確認(すべてのCANを同時表示)
```
ip link show
```
CANを停止
```
sudo ip link set can0 down
```
CANを立ち上げ
```
sudo ip link set can0 up
```

### 2.2 テストコード
#### 2.2.1 PiPERでグリッパーの開閉と手先を円軌道に動かす
以下のコマンドを実施
```
cd docker-PiPer-env/double_PiPer/src/test
python3 test_ctrlPiperJoint_can0.py
```
※コード中の`piper = Piper("can0")`を、動かしたいPiPERのCAN番号に揃える

can0~can3まではスクリプトを分けて用意
- python3 test_ctrlPiperJoint_can0.py
- python3 test_ctrlPiperJoint_can1.py
- python3 test_ctrlPiperJoint_can2.py
- python3 test_ctrlPiperJoint_can3.py

#### 2.2.2 PiPERの状態読み込み
手順1: dockerイメージ内で、rosを立ち上げる
```
roscore
```

手順2: 新しいterminalのタブを開き、起動済みのdockerイメージに入る
```
docker exec -it piper-env-image bash
sorc_devel
```
※`sorc_devel`コマンドは、ROSのcatkinファイルに移動して`source catkin/devel/setup.bash`を行う自作コマンド

手順3: PiPERのROSラウンチを立ち上げる
```
roslaunch piper start_leader.launch can_port:=can1 auto_enable:=true
```
ここで、
`can_port`は、ノードを立ち上げるPiPERのCAN番号を変更するオプション(デフォルトは"can1")
`auto_enable`は、プログラムでPiPERを動かすために、PiPERのモードをチェンジするオプション

手順4: さらに、新しいterminalのタブを開き、起動済みのdockerイメージに入る
```
docker exec -it piper-env-image bash
sorc_devel
```

手順5: PiPERのJoint角度とグリッパー角度を公開するROSトピックの信号を可視化
```
rostopic echo /joint_grip_pos
```


## 3. 単腕でleader-follower遠隔制御
手順1: 以下のコマンドを実施して、dockerイメージを立ち上げ、CANをアクティブ
```
sh run.sh
set_sdk
sorc_devel

bash can_activate.sh "<leader側のCAN番号>" 1000000 "<leader側のUSBポート番号>"
bash can_activate.sh "<follower側のCAN番号>" 1000000 "<follower側のUSBポート番号>"

roscore
```
※CAN番号は`can0`や`can1`など。USBポート番号は`1-2:1.0`や`1-2:1.0`など


手順2: 2つ目のterminalを開き、ROSラウンチを立ち上げる。
```
docker exec -it piper-env-image bash
sorc_devel
roslaunch piper single_leader_follower.launch can_follower_port:=can0 can_leader_port:=can1 auto_enable:=true
```
ここで、
`can_follower_port`は、PiPER(follower側)のCAN番号を変更するオプション(デフォルトは"can0")
`can_leader_port`は、PiPER(leader側)のCAN番号を変更するオプション(デフォルトは"can1")
`auto_enable`は、プログラムでPiPERを動かすために、PiPERのモードをチェンジするオプション

## 4. 双腕でleader-follower遠隔制御
手順1: 以下のコマンドを実施して、dockerイメージを立ち上げ、CANをアクティブ
```
sh run.sh
set_sdk
sorc_devel

bash can_activate.sh can0 1000000 "<右手のleader側のUSBポート番号>"
bash can_activate.sh can1 1000000 "<右手のfollower側のUSBポート番号>"
bash can_activate.sh can2 1000000 "<左手のleader側のUSBポート番号>"
bash can_activate.sh can3 1000000 "<左手のfollower側のUSBポート番号>"

roscore
```
※USBポート番号は`1-2:1.0`や`1-2:1.0`など


手順2: 2つ目のterminalを開き、ROSラウンチを立ち上げる。
```
docker exec -it piper-env-image bash
sorc_devel
roslaunch piper dual_leader_follower.launch can_follower_R_port:=can0 can_leader_R_port:=can1 can_follower_L_port:=can2 can_leader_L_port:=can3 auto_enable:=true
```
ここで、
`can_follower_R_port`は、PiPER(右手のfollower側)のCAN番号を変更するオプション(デフォルトは"can0")
`can_leader_R_port`は、PiPER(右手のleader側)のCAN番号を変更するオプション(デフォルトは"can1")
`can_follower_L_port`は、PiPER(左手のfollower側)のCAN番号を変更するオプション(デフォルトは"can2")
`can_leader_L_port`は、PiPER(左手のleader側)のCAN番号を変更するオプション(デフォルトは"can3")
`auto_enable`は、プログラムでPiPERを動かすために、PiPERのモードをチェンジするオプション

## 5. カメラ映像のpublishとsubscribe
手順0: カメラのUSBをPCに接続し、デバイスを認識できているか確認
```
ls  /dev/video*
```
`/dev/video0`や`/dev/video1`が出力されれば、デバイスを認識できている。

手順1: 以下のコマンドを実施して、dockerイメージを立ち上げ、セットアップ
```
sh run.sh
set_sdk
sorc_devel
```

手順2: 新しいターミナルを開き、カメラpublisherのラウンチを起動
```
roslaunch piper camera.launch
```

手順3: カメラのsubscriberを起動
```
docker exec -it piper-env-image2 bash
sorc_devel

python3 src/piper/scripts/camera_sub_single.py
```

テストコード
`docker-PiPER-env_ver2/double_PiPer/src/test`のフォルダ内に、カメラが起動できるかを確かめるテストコード`test_camera.py`を準備

以下のコマンドを実行すると、カメラ画像をウィンドウ表示(プログラムを終了したい場合は`q`キーを押す)
```
cd ~/docker_PiPER_env_ver2/double_PiPER
python3 src/test/test_camera.py
```
また、`docker-PiPER-env_ver2/double_PiPer/src/piper/script`のフォルダ内に、publisherやsubscriberの雛形がある。
- camera_pub.py
- camera_sub_single.py (カメラを1台使用する際のsubscriber)
- camera_pub_double.py (カメラを1台使用する際のsubscriber)
※subscriberは、適宜、スクリプト内のカメラ画像を購読するROS topic名を変更する必要がある
(`single_leader_follower.launch`や`double_leader_follower.launch`のラウンチファイル内にカメラpublisher機能を追加しているが、現在、コメントアウト中)

### トラブルシューティング
ROSでcatkin_makeが実行できない場合は、以下のコマンドでlogを削除
```
rm -rf build/ devel/ log/
```

ROSのラウンチやトピックがうまく表示されないときは、rosのsetup.bashを再読込
```
sorc_devel
```

### 実機なし・GUIなしで確認した項目
PiPER 実機がない状態でも、以下は確認可能。

```
cd ~/docker_PiPER_env_ver2/double_PiPER
catkin_make
source devel/setup.bash

python3 -c "import piper_sdk; print('piper_sdk ok')"
python3 -c "import rospy, cv2, numpy; print('python deps ok')"

rospack find piper
rospack find piper_msgs
rospack find piper_description

rosmsg show piper_msgs/PosCmd
rosmsg show piper_msgs/PiperStatusMsg
rossrv show piper_msgs/Enable
```

SSH や headless Docker 環境では RViz / joint_state_publisher_gui は表示できないため、以下のように GUI を無効化して起動する。

```
roslaunch piper_description display_xacro.launch use_gui:=false use_rviz:=false
```

別 terminal から確認:

```
sudo docker exec -it piper-env-image2 bash
sorc_devel
rostopic list
rostopic echo -n1 /joint_states
rosparam get /robot_description | head
```

確認済みの正常例:
- `/joint_states`, `/tf`, `/tf_static` が出る。
- `/joint_states` に `joint1` から `joint8` まで publish される。
- `/robot_description` に PiPER の URDF が入る。
- `docker exec` はホスト側で実行する。コンテナ内には `docker` command は入っていない。
